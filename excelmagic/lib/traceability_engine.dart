class TraceLink {
  final String sourceId;
  final int sourceRowIndex;
  final List<int> sinkRowIndices;

  TraceLink({
    required this.sourceId,
    required this.sourceRowIndex,
    required this.sinkRowIndices,
  });
}

class TraceResult {
  final List<TraceLink> links;
  final Set<int> orphanedSourceRows;
  final Set<int> brokenSinkRows;
  final int totalSourceIds;

  TraceResult({
    required this.links,
    required this.orphanedSourceRows,
    required this.brokenSinkRows,
    required this.totalSourceIds,
  });

  int get linkedCount => links.length;
  double get coverage =>
      totalSourceIds == 0 ? 0.0 : linkedCount / totalSourceIds;
}

TraceResult computeTrace({
  required List<List<dynamic>> sourceRows,
  required List<List<dynamic>> sinkRows,
  required int sourceCol,
  required int sinkCol,
}) {
  final Map<String, int> sourceIdToRow = {};
  for (int i = 0; i < sourceRows.length; i++) {
    if (sourceRows[i].length > sourceCol) {
      final id = sourceRows[i][sourceCol].toString().trim();
      if (id.isNotEmpty) sourceIdToRow[id] = i;
    }
  }

  final Map<String, List<int>> idToSinkRows = {};
  final Set<int> brokenSinkRows = {};

  for (int i = 0; i < sinkRows.length; i++) {
    if (sinkRows[i].length > sinkCol) {
      final ref = sinkRows[i][sinkCol].toString().trim();
      if (ref.isNotEmpty) {
        if (sourceIdToRow.containsKey(ref)) {
          idToSinkRows.putIfAbsent(ref, () => []).add(i);
        } else {
          brokenSinkRows.add(i);
        }
      }
    }
  }

  final List<TraceLink> links = [];
  final Set<int> orphanedSourceRows = {};

  for (final entry in sourceIdToRow.entries) {
    if (idToSinkRows.containsKey(entry.key)) {
      links.add(TraceLink(
        sourceId: entry.key,
        sourceRowIndex: entry.value,
        sinkRowIndices: idToSinkRows[entry.key]!,
      ));
    } else {
      orphanedSourceRows.add(entry.value);
    }
  }

  return TraceResult(
    links: links,
    orphanedSourceRows: orphanedSourceRows,
    brokenSinkRows: brokenSinkRows,
    totalSourceIds: sourceIdToRow.length,
  );
}
