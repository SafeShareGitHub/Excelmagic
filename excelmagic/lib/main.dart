import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart' as excel_pkg;
import 'dart:typed_data';
import 'dart:async';
import 'dart:html' as html;
import 'excel_doc_state.dart';
import 'traceability_view.dart';

void main() => runApp(const MaterialApp(
      home: ExcelViewer(),
      debugShowCheckedModeBanner: false,
    ));


class ExcelViewer extends StatefulWidget {
  const ExcelViewer({super.key});

  @override
  State<ExcelViewer> createState() => _ExcelViewerState();
}

class _ExcelViewerState extends State<ExcelViewer> {
  final ExcelDocState _leftDoc = ExcelDocState();
  final ExcelDocState _rightDoc = ExcelDocState();
  
  bool _isLoading = false;
  double _cellWidth = 180.0;
  double _cellHeight = 35.0;

  // --- LOGIC & PARSING ---

  Future<void> _loadExcel(ExcelDocState docState) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      withData: true,
    );

    if (result != null && result.files.first.bytes != null) {
      setState(() => _isLoading = true);
      
      // Use a small delay to allow UI to show loading spinner
      await Future.delayed(const Duration(milliseconds: 100));

      try {
        var excel = excel_pkg.Excel.decodeBytes(result.files.first.bytes!);
        docState.clear();
        docState.fileName = result.files.first.name;

        for (var table in excel.tables.keys) {
          List<List<dynamic>> rows = [];
          for (var row in excel.tables[table]!.rows) {
            rows.add(row.map((cell) => cell?.value?.toString() ?? "").toList());
          }
          docState.sheets[table] = rows;
        }

        if (docState.sheets.isNotEmpty) {
          docState.activeSheetName = docState.sheets.keys.first;
          _validate(docState);
        }
      } catch (e) {
        debugPrint("Error: $e");
      }
      
      setState(() => _isLoading = false);
    }
  }

  void _validate(ExcelDocState docState) {
    if (docState.activeSheetName == null) return;
    docState.errorRows.clear();
    var rows = docState.sheets[docState.activeSheetName]!;
    
    for (int i = 0; i < rows.length; i++) {
      if (rows[i].length > 5) {
        String formula = rows[i][5].toString().trim();
        if (formula.isNotEmpty && (!formula.toUpperCase().startsWith("IF(") || !_isBalanced(formula))) {
          docState.errorRows.add(i);
        }
      }
    }
  }

  bool _isBalanced(String s) {
    int c = 0;
    for (var r in s.runes) {
      if (r == 40) c++; if (r == 41) c--;
      if (c < 0) return false;
    }
    return c == 0;
  }

  // --- UI COMPONENTS ---

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text('High-Performance Excel Validator'),
          backgroundColor: const Color(0xFF1B2631),
          foregroundColor: Colors.white,
          elevation: 0,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Compare'),
              Tab(text: 'Traceability'),
            ],
            indicatorColor: Colors.lightBlueAccent,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white54,
          ),
        ),
        body: TabBarView(
          children: [
            Stack(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildDocColumn(_leftDoc)),
                    const VerticalDivider(width: 1, color: Colors.grey),
                    Expanded(child: _buildDocColumn(_rightDoc)),
                  ],
                ),
                if (_isLoading) _buildLoadingOverlay(),
              ],
            ),
            TraceabilityView(leftDoc: _leftDoc, rightDoc: _rightDoc),
          ],
        ),
      ),
    );
  }

  Widget _buildDocColumn(ExcelDocState doc) {
    return Column(
      children: [
        _buildToolbar(doc),
        if (doc.sheets.length > 1) _buildSheetTabs(doc),
        Expanded(
          child: doc.activeSheetName == null
              ? const Center(child: Text("Load Excel to begin"))
              : _buildFastGrid(doc),
        ),
      ],
    );
  }

  Widget _buildToolbar(ExcelDocState doc) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.grey[100],
      child: Row(
        children: [
          Expanded(
            child: Text(doc.fileName, 
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              overflow: TextOverflow.ellipsis),
          ),
          IconButton(
            icon: const Icon(Icons.file_upload_outlined, size: 20),
            onPressed: () => _loadExcel(doc),
            tooltip: "Upload File",
          ),
          IconButton(
            icon: Icon(Icons.bug_report, size: 20, 
              color: doc.showOnlyErrors ? Colors.red : Colors.grey),
            onPressed: () => setState(() => doc.showOnlyErrors = !doc.showOnlyErrors),
            tooltip: "Toggle Error Filter",
          ),
        ],
      ),
    );
  }

  Widget _buildSheetTabs(ExcelDocState doc) {
    return Container(
      height: 30,
      color: Colors.grey[200],
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: doc.sheets.keys.map((name) {
          bool isActive = doc.activeSheetName == name;
          return GestureDetector(
            onTap: () => setState(() {
              doc.activeSheetName = name;
              doc.editingCell = null;
              _validate(doc);
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isActive ? Colors.white : Colors.transparent,
                border: Border(bottom: BorderSide(color: isActive ? Colors.blue : Colors.transparent, width: 2)),
              ),
              child: Text(name, style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.bold : FontWeight.normal)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFastGrid(ExcelDocState doc) {
    final allRows = doc.sheets[doc.activeSheetName]!;
    final filteredIndices = doc.showOnlyErrors 
        ? doc.errorRows.toList() 
        : List.generate(allRows.length, (i) => i);

    return Scrollbar(
      thumbVisibility: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: (allRows.isEmpty ? 8 : allRows.first.length) * _cellWidth + 40,
          child: Column(
            children: [
              // Header Row
              _buildHeaderRow(allRows.isEmpty ? 8 : allRows.first.length),
              // Virtualized Body
              Expanded(
                child: ListView.builder(
                  itemCount: filteredIndices.length,
                  itemExtent: _cellHeight,
                  itemBuilder: (context, index) {
                    int rowIndex = filteredIndices[index];
                    return _buildRow(doc, rowIndex, allRows[rowIndex]);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderRow(int colCount) {
    return Container(
      color: Colors.grey[300],
      height: _cellHeight,
      child: Row(
        children: [
          _buildStaticCell("#", 40, true),
          ...List.generate(colCount, (i) => _buildStaticCell(_getColName(i), _cellWidth, true)),
        ],
      ),
    );
  }

  Widget _buildRow(ExcelDocState doc, int rowIndex, List<dynamic> rowData) {
    bool isErrorRow = doc.errorRows.contains(rowIndex);
    return Container(
      height: _cellHeight,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey[200]!, width: 0.5)),
        color: isErrorRow ? Colors.red[50] : Colors.white,
      ),
      child: Row(
        children: [
          _buildStaticCell((rowIndex + 1).toString(), 40, false, color: Colors.grey[100]),
          ...rowData.asMap().entries.map((entry) {
            return _buildInteractiveCell(doc, rowIndex, entry.key, entry.value.toString());
          }),
        ],
      ),
    );
  }

  Widget _buildInteractiveCell(ExcelDocState doc, int r, int c, String val) {
    bool isEditing = doc.editingCell != null && doc.editingCell![0] == r && doc.editingCell![1] == c;
    bool isColumnFError = doc.errorRows.contains(r) && c == 5;

    return GestureDetector(
      onDoubleTap: () => setState(() => doc.editingCell = [r, c]),
      child: Container(
        width: _cellWidth,
        height: _cellHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: Colors.grey[200]!, width: 0.5)),
          color: isEditing ? Colors.blue[50] : Colors.transparent,
        ),
        alignment: Alignment.centerLeft,
        child: isEditing 
          ? TextField(
              autofocus: true,
              controller: TextEditingController(text: val),
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(border: InputBorder.none, isDense: true),
              onSubmitted: (newVal) => setState(() {
                doc.sheets[doc.activeSheetName]![r][c] = newVal;
                doc.editingCell = null;
                if (c == 5) _validate(doc);
              }),
            )
          : Text(val, 
              overflow: TextOverflow.ellipsis, 
              style: TextStyle(fontSize: 12, 
                color: isColumnFError ? Colors.red : Colors.black,
                fontWeight: isColumnFError ? FontWeight.bold : FontWeight.normal)),
      ),
    );
  }

  Widget _buildStaticCell(String text, double w, bool isBold, {Color? color}) {
    return Container(
      width: w,
      height: _cellHeight,
      color: color,
      alignment: Alignment.center,
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.white70,
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  String _getColName(int i) {
    String res = "";
    while (i >= 0) {
      res = String.fromCharCode((i % 26) + 65) + res;
      i = (i ~/ 26) - 1;
    }
    return res;
  }
}