import '../model/common.dart';

double crossCount(LayoutGraph g, List<List<String>> layering) {
  double cc = 0;
  for (var i = 1; i < layering.length; ++i) {
    cc += _twoLayerCrossCount(g, layering[i - 1], layering[i]);
  }
  return cc;
}

double _twoLayerCrossCount(
  LayoutGraph graph,
  List<String> northLayer,
  List<String> southLayer,
) {
  Map<String, int> southPos = {};
  for (int i = 0; i < southLayer.length; i++) {
    southPos[southLayer[i]] = i;
  }
  List<SouthEntry> southEntries = [];
  for (var ele in northLayer) {
    List<SouthEntry> v = List.from(
      (graph.outEdges(ele) ?? []).map((e) {
        int pos = southPos[e.w]!;
        num weight = graph.edge(e)!.weight!;
        return SouthEntry(pos, weight);
      }),
    );
    v.sort((a, b) {
      return a.pos.compareTo(b.pos);
    });
    southEntries.addAll(v);
  }

  int firstIndex = 1;
  while (firstIndex < southLayer.length) {
    firstIndex <<= 1;
  }
  var treeSize = 2 * firstIndex - 1;
  firstIndex -= 1;
  List<num> tree = List.filled(treeSize, 0);

  // Calculate the weighted crossings
  double cc = 0;
  for (var entry in southEntries) {
    int index = entry.pos + firstIndex;
    tree[index] += entry.weight;
    num weightSum = 0;
    while (index > 0) {
      if ((index % 2) != 0) {
        weightSum += tree[index + 1];
      }
      index = (index - 1) >> 1;
      tree[index] += entry.weight;
    }
    cc += (entry.weight * weightSum);
  }
  return cc;
}

class SouthEntry {
  int pos;
  num weight;

  SouthEntry(this.pos, this.weight);
}
