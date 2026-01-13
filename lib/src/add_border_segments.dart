import 'package:dart_dagre/src/util.dart';

import 'model/common.dart';

void addBorderSegments(LayoutGraph graph) {
  void dfs(String v) {
    final children = graph.children(v);
    final node = graph.node(v)!;
    if (children.isNotEmpty) {
      children.forEach(dfs);
    }
    if (node.minRank != null) {
      node.borderLeft = [];
      node.borderRight = [];
      for (var rank = node.minRank!, maxRank = node.maxRank! + 1; rank < maxRank; ++rank) {
        _addBorderNode(graph, BorderType.borderLeft, "_bl", v, node, rank);
        _addBorderNode(graph, BorderType.borderRight, "_br", v, node, rank);
      }
    }
  }

  graph.children().forEach(dfs);
}

void _addBorderNode(LayoutGraph g, BorderType prop, String prefix, String sg, NodeAttr sgNode, int rank) {
  final label = NodeAttr(width: 0, height: 0, rank: rank, borderType: prop);
  final bl = prop == BorderType.borderLeft ? sgNode.borderLeft : sgNode.borderRight;

  final prev = bl != null && rank > 0 && rank - 1 < bl.length ? bl[rank - 1] : null;
  final curr = addDummyNode(g, Dummy.border, label, prefix);

  while (bl!.length <= rank) {
    bl.add('');
  }
  bl[rank] = curr;

  g.setParent(curr, sg);
  if (prev != null && prev.isNotEmpty) {
    g.setEdge(prev, curr, EdgeAttr(weight: 1));
  }
}
