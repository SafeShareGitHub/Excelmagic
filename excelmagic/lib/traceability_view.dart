import 'package:flutter/material.dart';
import 'excel_doc_state.dart';
import 'traceability_engine.dart';
import 'sankey_view.dart';
import 'arc3d_view.dart';

class TraceabilityView extends StatefulWidget {
  final ExcelDocState leftDoc;
  final ExcelDocState rightDoc;

  const TraceabilityView({
    super.key,
    required this.leftDoc,
    required this.rightDoc,
  });

  @override
  State<TraceabilityView> createState() => _TraceabilityViewState();
}

class _TraceabilityViewState extends State<TraceabilityView>
    with AutomaticKeepAliveClientMixin {
  int? _sourceCol;
  int? _sinkCol;
  bool _show3D = false;
  TraceResult? _result;

  @override
  bool get wantKeepAlive => true;

  void _runTrace() {
    final sc = _sourceCol, sk = _sinkCol;
    if (sc == null || sk == null) return;
    if (widget.leftDoc.activeSheetName == null ||
        widget.rightDoc.activeSheetName == null) return;
    setState(() {
      _result = computeTrace(
        sourceRows: widget.leftDoc.sheets[widget.leftDoc.activeSheetName]!,
        sinkRows: widget.rightDoc.sheets[widget.rightDoc.activeSheetName]!,
        sourceCol: sc,
        sinkCol: sk,
      );
    });
  }

  List<DropdownMenuItem<int>> _colItems(ExcelDocState doc) {
    if (doc.activeSheetName == null) return [];
    final rows = doc.sheets[doc.activeSheetName]!;
    if (rows.isEmpty) return [];
    return List.generate(rows.first.length, (i) {
      final letter = _colLetter(i);
      final header = rows.first[i].toString().trim();
      final label = header.isEmpty ? letter : '$letter: $header';
      return DropdownMenuItem(
        value: i,
        child: Text(label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 12)),
      );
    });
  }

  String _colLetter(int i) {
    String r = '';
    while (i >= 0) {
      r = String.fromCharCode((i % 26) + 65) + r;
      i = (i ~/ 26) - 1;
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        _buildConfigBar(),
        if (_result != null) _buildStatsBar(_result!),
        Expanded(
          child: _result == null
              ? _buildEmptyState()
              : _show3D
                  ? Arc3DView(
                      leftDoc: widget.leftDoc,
                      rightDoc: widget.rightDoc,
                      result: _result!,
                      sourceCol: _sourceCol!,
                      sinkCol: _sinkCol!,
                    )
                  : SankeyView(
                      leftDoc: widget.leftDoc,
                      rightDoc: widget.rightDoc,
                      result: _result!,
                      sourceCol: _sourceCol!,
                      sinkCol: _sinkCol!,
                    ),
        ),
      ],
    );
  }

  Widget _buildConfigBar() {
    final leftItems = _colItems(widget.leftDoc);
    final rightItems = _colItems(widget.rightDoc);
    final safeSource =
        (_sourceCol != null && _sourceCol! < leftItems.length) ? _sourceCol : null;
    final safeSink =
        (_sinkCol != null && _sinkCol! < rightItems.length) ? _sinkCol : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: const Color(0xFF1B2631),
      child: Row(
        children: [
          const Text('Source ID col:',
              style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 8),
          _dropdown(leftItems, safeSource, (v) {
            setState(() {
              _sourceCol = v;
              _result = null;
            });
          }),
          const SizedBox(width: 20),
          const Icon(Icons.arrow_forward, color: Colors.white38, size: 16),
          const SizedBox(width: 20),
          const Text('Sink ref col:',
              style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 8),
          _dropdown(rightItems, safeSink, (v) {
            setState(() {
              _sinkCol = v;
              _result = null;
            });
          }),
          const Spacer(),
          const Text('2D',
              style: TextStyle(color: Colors.white38, fontSize: 11)),
          Switch(
            value: _show3D,
            onChanged: (v) => setState(() => _show3D = v),
            activeThumbColor: Colors.lightBlueAccent,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const Text('3D',
              style: TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.account_tree_outlined, size: 16),
            label: const Text('Trace', style: TextStyle(fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.lightBlueAccent,
              foregroundColor: Colors.black87,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed:
                (safeSource != null && safeSink != null) ? _runTrace : null,
          ),
        ],
      ),
    );
  }

  Widget _dropdown(
    List<DropdownMenuItem<int>> items,
    int? value,
    ValueChanged<int?> onChanged,
  ) {
    if (items.isEmpty) {
      return const Text('(load file)',
          style: TextStyle(color: Colors.white30, fontSize: 11));
    }
    return SizedBox(
      width: 165,
      child: DropdownButton<int>(
        value: value,
        isExpanded: true,
        hint: const Text('Select',
            style: TextStyle(color: Colors.white38, fontSize: 12)),
        dropdownColor: const Color(0xFF263747),
        iconEnabledColor: Colors.white54,
        underline: Container(height: 1, color: Colors.white24),
        items: items,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildStatsBar(TraceResult r) {
    final pct = (r.coverage * 100).toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      color: Colors.grey[100],
      child: Row(
        children: [
          _chip('Coverage', '$pct%',
              r.coverage >= 1.0 ? Colors.green : Colors.orange),
          const SizedBox(width: 10),
          _chip('Linked', '${r.linkedCount} / ${r.totalSourceIds}',
              Colors.blue),
          const SizedBox(width: 10),
          _chip('Orphaned', '${r.orphanedSourceRows.length}',
              r.orphanedSourceRows.isEmpty ? Colors.green : Colors.red),
          const SizedBox(width: 10),
          _chip('Broken refs', '${r.brokenSinkRows.length}',
              r.brokenSinkRows.isEmpty ? Colors.green : Colors.orange),
        ],
      ),
    );
  }

  Widget _chip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: RichText(
        text: TextSpan(children: [
          TextSpan(
              text: '$label: ',
              style: TextStyle(fontSize: 11, color: color)),
          TextSpan(
              text: value,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: color)),
        ]),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.account_tree_outlined, size: 48, color: Colors.black12),
          SizedBox(height: 12),
          Text(
            'Select source and sink columns, then click Trace',
            style: TextStyle(color: Colors.black38, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
