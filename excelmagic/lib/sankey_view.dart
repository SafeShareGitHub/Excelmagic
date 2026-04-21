import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'excel_doc_state.dart';
import 'traceability_engine.dart';

class SankeyView extends StatelessWidget {
  final ExcelDocState leftDoc;
  final ExcelDocState rightDoc;
  final TraceResult result;
  final int sourceCol;
  final int sinkCol;

  const SankeyView({
    super.key,
    required this.leftDoc,
    required this.rightDoc,
    required this.result,
    required this.sourceCol,
    required this.sinkCol,
  });

  @override
  Widget build(BuildContext context) {
    final sourceRows = leftDoc.sheets[leftDoc.activeSheetName]!;
    final sinkRows = rightDoc.sheets[rightDoc.activeSheetName]!;

    final srcNodes = _buildSourceNodes(sourceRows);
    final snkNodes = _buildSinkNodes(sinkRows);

    return LayoutBuilder(
      builder: (context, constraints) {
        const topPad = 40.0;
        const rowSpacing = _SankeyPainter.rowSpacing;
        final contentH =
            topPad + math.max(srcNodes.length, snkNodes.length) * rowSpacing + 24;
        final height = math.max(constraints.maxHeight, contentH);

        return SingleChildScrollView(
          child: SizedBox(
            width: constraints.maxWidth,
            height: height,
            child: CustomPaint(
              painter: _SankeyPainter(
                sourceNodes: srcNodes,
                sinkNodes: snkNodes,
                result: result,
              ),
            ),
          ),
        );
      },
    );
  }

  List<_SNode> _buildSourceNodes(List<List<dynamic>> rows) {
    final nodes = <_SNode>[];
    for (int i = 0; i < rows.length; i++) {
      if (rows[i].length > sourceCol) {
        final id = rows[i][sourceCol].toString().trim();
        if (id.isNotEmpty) {
          nodes.add(_SNode(
            id: id,
            rowIndex: i,
            isOrphaned: result.orphanedSourceRows.contains(i),
          ));
        }
      }
    }
    return nodes;
  }

  List<_SNode> _buildSinkNodes(List<List<dynamic>> rows) {
    final nodes = <_SNode>[];
    for (int i = 0; i < rows.length; i++) {
      if (rows[i].length > sinkCol) {
        final id = rows[i][sinkCol].toString().trim();
        if (id.isNotEmpty) {
          nodes.add(_SNode(
            id: id,
            rowIndex: i,
            isBroken: result.brokenSinkRows.contains(i),
          ));
        }
      }
    }
    return nodes;
  }
}

class _SNode {
  final String id;
  final int rowIndex;
  final bool isOrphaned;
  final bool isBroken;

  _SNode({
    required this.id,
    required this.rowIndex,
    this.isOrphaned = false,
    this.isBroken = false,
  });
}

class _SankeyPainter extends CustomPainter {
  final List<_SNode> sourceNodes;
  final List<_SNode> sinkNodes;
  final TraceResult result;

  static const double nodeH = 28;
  static const double nodeW = 160;
  static const double rowSpacing = 38;
  static const double topPad = 40;
  static const double hPad = 20;

  const _SankeyPainter({
    required this.sourceNodes,
    required this.sinkNodes,
    required this.result,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final leftX = hPad;
    final rightX = size.width - nodeW - hPad;

    _drawHeader(canvas, leftX + nodeW / 2, 'SOURCE');
    _drawHeader(canvas, rightX + nodeW / 2, 'SINK');

    final Map<int, double> srcY = {};
    for (int i = 0; i < sourceNodes.length; i++) {
      srcY[sourceNodes[i].rowIndex] = topPad + i * rowSpacing;
    }
    final Map<int, double> snkY = {};
    for (int i = 0; i < sinkNodes.length; i++) {
      snkY[sinkNodes[i].rowIndex] = topPad + i * rowSpacing;
    }

    // Arcs behind nodes
    for (final link in result.links) {
      final sy = srcY[link.sourceRowIndex];
      if (sy == null) continue;
      for (final sr in link.sinkRowIndices) {
        final dy = snkY[sr];
        if (dy == null) continue;
        final src = Offset(leftX + nodeW, sy + nodeH / 2);
        final dst = Offset(rightX, dy + nodeH / 2);
        final mx = (src.dx + dst.dx) / 2;
        final path = Path()
          ..moveTo(src.dx, src.dy)
          ..cubicTo(mx, src.dy, mx, dst.dy, dst.dx, dst.dy);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.lightBlue.withValues(alpha: 0.45)
            ..strokeWidth = 1.5,
        );
      }
    }

    for (final n in sourceNodes) {
      _drawNode(
        canvas, leftX, srcY[n.rowIndex]!, n.id,
        n.isOrphaned ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
        n.isOrphaned ? Colors.red : const Color(0xFF388E3C),
      );
    }
    for (final n in sinkNodes) {
      _drawNode(
        canvas, rightX, snkY[n.rowIndex]!, n.id,
        n.isBroken ? const Color(0xFFFFF3E0) : const Color(0xFFE3F2FD),
        n.isBroken ? Colors.orange : const Color(0xFF1565C0),
      );
    }
  }

  void _drawHeader(Canvas canvas, double cx, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 11,
          color: Colors.black45,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, 14));
  }

  void _drawNode(Canvas canvas, double x, double y, String label,
      Color fill, Color border) {
    final rr = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, nodeW, nodeH),
      const Radius.circular(4),
    );
    canvas.drawRRect(rr, Paint()..color = fill);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style:
            TextStyle(fontSize: 11, color: border, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: nodeW - 12);
    tp.paint(canvas, Offset(x + 6, y + (nodeH - tp.height) / 2));
  }

  @override
  bool shouldRepaint(_SankeyPainter old) => true;
}
