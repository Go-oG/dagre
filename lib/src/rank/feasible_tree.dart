import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/rank/util.dart';

import '../graph/graph.dart';

Graph<Object, TreeNodeLabel, TreeEdgeLabel> feasibleTree(LayoutGraph graph) {
  final tree = Graph<Object, TreeNodeLabel, TreeEdgeLabel>(directed: false);
  final nodes = graph.nodes();
  if (nodes.isEmpty) {
    throw ArgumentError("Graph must have at least one node");
  }
  final start = nodes.first;
  final size = graph.nodeCount();
  tree.setNode(start, TreeNodeLabel());

  Edge? edge;
  num delta;
  while (tightTree(tree, graph) < size) {
    edge = _findMinSlackEdge(tree, graph);
    if (edge == null) {
      break;
    }

    delta = tree.hasNode(edge.v) ? slack(graph, edge) : -slack(graph, edge);
    _shiftRanks(tree, graph, delta);
  }
  return tree;
}

int tightTree(
  Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree,
  LayoutGraph graph,
) {
  void dfs(String v) {
    final nodeEdges = graph.nodeEdges(v);
    if (nodeEdges == null) {
      return;
    }

    for (var e in nodeEdges) {
      final edgeV = e.v;
      final w = (v == edgeV) ? e.w : edgeV;
      if (!tree.hasNode(w) && slack(graph, e) == 0) {
        tree.setNode(w, TreeNodeLabel());
        tree.setEdge(v, w, TreeEdgeLabel());
        dfs(w);
      }
    }
  }

  tree.nodes().forEach(dfs);
  return tree.nodeCount();
}

Edge? _findMinSlackEdge(
  Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree,
  LayoutGraph graph,
) {
  final edges = graph.edges();
  if (edges.isEmpty) {
    return null;
  }

  List<dynamic> acc = [double.infinity, null];
  for (var edge in edges) {
    num edgeSlack = double.infinity;
    if (tree.hasNode(edge.v) != tree.hasNode(edge.w)) {
      edgeSlack = slack(graph, edge);
    }
    if (edgeSlack < acc[0]) {
      acc = [edgeSlack, edge];
      continue;
    }
  }
  return acc[1];
}

void _shiftRanks(
  Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree,
  LayoutGraph graph,
  num delta,
) {
  for (var v in tree.nodes()) {
    final node = graph.node(v)!;
    node.rank = node.rank! + delta;
  }
}

class TreeNodeLabel {
  num? low;
  double? lim;
  String? parent;

  TreeNodeLabel({this.lim, this.low, this.parent});
}

class TreeEdgeLabel {
  double? cutValue;

  TreeEdgeLabel({this.cutValue});
}
