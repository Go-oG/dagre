import 'package:collection/collection.dart';
import 'package:dart_dagre/src/rank/util.dart';
import 'package:dart_dagre/src/util/list_util.dart';

import '../graph/alg/postorder.dart';
import '../graph/alg/preorder.dart';
import '../graph/graph.dart';
import '../model/common.dart';
import '../util.dart' as util;
import 'feasible_tree.dart';

void networkSimplex(LayoutGraph graph) {
  graph = util.simplify(graph);
  longestPath(graph);
  final tree = feasibleTree(graph);
  _initLowLimValues(tree);
  _initCutValues(tree, graph);
  Edge? e;
  Edge f;
  while ((e = leaveEdge(tree)) != null) {
    f = _enterEdge(tree, graph, e!);
    _exchangeEdges(tree, graph, e, f);
  }
}

void _initCutValues(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, LayoutGraph g) {
  List<String> vs = postorder(tree, tree.nodes());
  for (var v in vs.slice(0, vs.length - 1)) {
    _assignCutValue(tree, g, v);
  }
}

void _assignCutValue(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, LayoutGraph g, String child) {
  final childLab = tree.node(child)!;
  final parent = childLab.parent;
  final edge = tree.edge(child, parent);
  edge?.cutValue = _calcCutValue(tree, g, child);
}

double _calcCutValue(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, LayoutGraph graph, String child) {
  final childLab = tree.node(child)!;
  final parent = childLab.parent!;

  bool childIsTail = true;
  EdgeAttr? graphEdge = graph.edge(child, parent);

  double cutValue = 0;

  if (graphEdge == null) {
    childIsTail = false;
    graphEdge = graph.edge(parent, child);
  }
  cutValue = graphEdge!.weight!;

  graph.nodeEdges(child)?.forEach((e) {
    bool isOutEdge = e.v == child;
    String other = isOutEdge ? e.w : e.v;

    if (other != parent) {
      bool pointsToHead = isOutEdge == childIsTail;
      num otherWeight = graph.edge(e)!.weight!;

      cutValue += pointsToHead ? otherWeight : -otherWeight;
      if (_isTreeEdge(tree, child, other)) {
        final otherCutValue = tree.edge(child, other)!.cutValue!;
        cutValue += pointsToHead ? -otherCutValue : otherCutValue;
      }
    }
  });

  return cutValue;
}

void _initLowLimValues(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, [String? root]) {
  root ??= tree.nodes().first;
  _dfsAssignLowLim(tree, {}, 1, root);
}

double _dfsAssignLowLim(
  Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree,
  Map<String, bool> visited,
  double nextLim,
  String v, [
  String? parent,
]) {
  double low = nextLim;
  final label = tree.node(v)!;
  visited[v] = true;

  tree.neighbors(v)?.forEach((w) {
    if (!visited.containsKey(w)) {
      nextLim = _dfsAssignLowLim(tree, visited, nextLim, w, v);
    }
  });

  label.low = low;
  label.lim = nextLim++;
  if (parent != null) {
    label.parent = parent;
  } else {
    label.parent = null;
  }
  return nextLim;
}

Edge? leaveEdge(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree) {
  return tree.edges().find((e) {
    var value = tree.edge(e)!.cutValue!;
    return value < 0;
  });
}

Edge _enterEdge(Graph<Object, TreeNodeLabel, TreeEdgeLabel> t, LayoutGraph g, Edge edge) {
  var v = edge.v;
  var w = edge.w;

  if (!g.hasEdge(v, w)) {
    v = edge.w;
    w = edge.v;
  }

  final vLabel = t.node(v)!;
  final wLabel = t.node(w)!;
  var tailLabel = vLabel;
  var flip = false;

  if (vLabel.lim! > wLabel.lim!) {
    tailLabel = wLabel;
    flip = true;
  }

  var candidates = g.edges().filter((edge) {
    return flip == _isDescendant(t, t.node(edge.v)!, tailLabel) && flip != _isDescendant(t, t.node(edge.w)!, tailLabel);
  });

  return candidates.reduce((acc, edge) {
    if (slack(g, edge) < slack(g, acc)) {
      return edge;
    }
    return acc;
  });
}

void _exchangeEdges(Graph<Object, TreeNodeLabel, TreeEdgeLabel> t, LayoutGraph g, Edge e, Edge f) {
  var v = e.v;
  var w = e.w;
  t.removeEdge(v, w);
  t.setEdge(f.v, f.w, TreeEdgeLabel());
  _initLowLimValues(t);
  _initCutValues(t, g);
  _updateRanks(t, g);
}

void _updateRanks(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, LayoutGraph g) {
  String root = tree.nodes().firstWhere((v) {
    return tree.node(v)!.parent == null;
  });

  for (var v in preorder(tree, [root]).slice(1)) {
    final treeNode = tree.node(v)!;
    final parent = treeNode.parent!;
    var edge = g.edge(v, parent);
    var flipped = false;
    if (edge == null) {
      edge = g.edge(parent, v);
      flipped = true;
    }
    g.node(v)?.rank = g.node(parent)!.rank! + (flipped ? edge!.minLen! : -edge!.minLen!);
  }
}

bool _isTreeEdge(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, String u, String v) => tree.hasEdge(u, v);

bool _isDescendant(Graph<Object, TreeNodeLabel, TreeEdgeLabel> tree, TreeNodeLabel vLabel, TreeNodeLabel rootLabel) {
  return rootLabel.low! <= vLabel.lim! && vLabel.lim! <= rootLabel.lim!;
}
