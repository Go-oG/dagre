import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/util.dart' as util;
import 'package:dart_dagre/src/util/list_util.dart';

void run(LayoutGraph g) {
  final root = util.addDummyNode(g, Dummy.root, NodeAttr(), "_root");
  final Map<String, int> depths = _treeDepths(g);
  final double height = max(depths.values)! - 1;
  final double nodeSep = 2 * height + 1;
  g.attr()!.nestingRoot = root;

  for (var e in g.edges()) {
    var p = g.edge(e)!;
    p.minLen = (p.minLen! * nodeSep);
  }
  double weight = _sumWeights(g) + 1;
  g.children().forEach((child) {
    _dfs(g, root, nodeSep, weight, height, depths, child);
  });

  g.attr()!.nodeRankFactor = nodeSep;
}

void _dfs(LayoutGraph g, String root, double nodeSep, double weight, double height, Map<String, int> depths, String v) {
  var children = g.children(v);
  if (children.isEmpty) {
    if (v != root) {
      g.setEdge(root, v, EdgeAttr(weight: 0, minLen: nodeSep));
    }
    return;
  }

  final top = util.addBorderNode(g, "_bt");
  final bottom = util.addBorderNode(g, "_bb");
  final label = g.node(v)!;

  g.setParent(top, v);
  label.borderTop = top;
  g.setParent(bottom, v);
  label.borderBottom = bottom;

  for (var child in children) {
    _dfs(g, root, nodeSep, weight, height, depths, child);
    final childNode = g.node(child)!;
    final childTop = childNode.borderTop ?? child;
    final childBottom = childNode.borderBottom ?? child;
    final thisWeight = childNode.borderTop != null ? weight : 2 * weight;
    final minlen = childTop != childBottom ? 1 : (height - depths[v]! + 1);
    g.setEdge(top, childTop, EdgeAttr(weight: thisWeight, minLen: minlen.toDouble(), nestingEdge: true));
    g.setEdge(childBottom, bottom, EdgeAttr(weight: thisWeight, minLen: minlen.toDouble(), nestingEdge: true));
  }

  if (g.parent(v) == null) {
    g.setEdge(root, top, EdgeAttr(weight: 0, minLen: height + depths[v]!));
  }
}

Map<String, int> _treeDepths(LayoutGraph graph) {
  Map<String, int> depths = {};

  void dfs(String v, int depth) {
    final children = graph.children(v);
    if (children.isNotEmpty) {
      for (var c in children) {
        dfs(c, depth + 1);
      }
    }
    depths[v] = depth;
  }

  graph.children().forEach((e) => dfs(e, 1));
  return depths;
}

num _sumWeights(LayoutGraph g) {
  return g.edges().reduce2<num>((acc, e) {
    return e + g.edge(acc)!.weight!;
  }, 0);
}

void cleanup(LayoutGraph g) {
  final graphLabel = g.attr()!;
  g.removeNode(graphLabel.nestingRoot!);
  graphLabel.nestingRoot = null;

  for (var e in g.edges()) {
    var edge = g.edge(e)!;
    if (edge.nestingEdge == true) {
      g.removeEdge(e);
    }
  }
}
