import 'package:collection/collection.dart';
import 'package:dart_dagre/src/util/list_util.dart';
import 'package:dart_dagre/src/util/util.dart';

import '../model/common.dart';
import '../util.dart' as util;

List<List<String>> initOrder(LayoutGraph graph, [NodeCollection oldNodes]) {
  Map<String, bool> visited = {};
  final simpleNodes = graph.nodes().filter((v) {
    return graph.children(v).isEmpty;
  });
  final simpleNodesRanks = simpleNodes
      .map((e) => graph.node(e)!.rank!)
      .toList();
  final maxRank = simpleNodesRanks.max;

  List<List<String>> layers = List.from(
    range(0, maxRank.toInt() + 1).map<List<String>>((e) {
      return [];
    }),
  );

  void dfs(String v) {
    if (visited.containsKey(v)) return;
    visited[v] = true;
    final node = graph.node(v)!;
    layers[node.rank!.toInt()].add(v);
    final successors = List<String>.from(graph.successors(v) ?? <String>[])
      ..sort((a, b) {
        return util.compareByOldOrder(oldNodes, graph.node(a)!, graph.node(b)!);
      });
    successors.forEach(dfs);
  }

  var orderedVs = simpleNodes;
  orderedVs.sort((a, b) {
    return graph.node(a)!.rank!.compareTo(graph.node(b)!.rank!);
  });
  orderedVs.forEach(dfs);
  return layers;
}
