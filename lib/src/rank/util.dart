import 'package:collection/collection.dart';
import 'package:dart_dagre/src/model/common.dart';

import '../graph/graph.dart';

void longestPath(LayoutGraph graph) {
  Map<String, bool> visited = {};

  num dfs(String v) {
    final label = graph.node(v)!;
    if (visited.containsKey(v)) {
      return label.rank!;
    }
    visited[v] = true;
    final outEdges = graph.outEdges(v);
    final List<num> outEdgesMinLens =
        outEdges?.map((e) => dfs(e.w) - graph.edge(e)!.minLen!).toList() ?? [];
    num? rank = outEdgesMinLens.minOrNull;
    if (rank == null || rank.isInfinite) {
      rank = 0;
    }
    label.rank = rank;
    return rank;
  }

  for (var s in graph.sources()) {
    dfs(s);
  }
}

num slack(LayoutGraph g, Edge e) {
  var r1 = g.node(e.w)!.rank!;
  var r2 = g.node(e.v)!.rank!;
  return r1 - r2 - g.edge(e)!.minLen!;
}
