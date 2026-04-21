class ExcelDocState {
  String fileName = 'No File';
  Map<String, List<List<dynamic>>> sheets = {};
  String? activeSheetName;
  Set<int> errorRows = {};
  bool showOnlyErrors = false;
  List<int>? editingCell;

  void clear() {
    fileName = 'No File';
    sheets = {};
    activeSheetName = null;
    errorRows = {};
    editingCell = null;
  }
}
