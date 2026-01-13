import 'package:dart_dagre/src/graph/graph.dart';
import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/util.dart' as util;

void run(LayoutGraph g) {
  g.attr()!.dummyChains = <String>[];
  for (var edge in g.edges()) {
    _normalizeEdge(g, edge);
  }
}

void _normalizeEdge(LayoutGraph g, Edge e) {
  var v = e.v;
  num vRank = g.node(v)!.rank!;
  final w = e.w;
  final wRank = g.node(w)!.rank!;
  final name = e.name;
  final edgeLabel = g.edge(e);
  final labelRank = edgeLabel?.labelRank;
  if (wRank == vRank + 1) return;
  g.removeEdge(e);

  String dummy;
  NodeAttr attrs;
  int i = 0;
  for (++vRank; vRank < wRank; ++i, ++vRank) {
    edgeLabel!.points = [];
    attrs = NodeAttr(width: 0, height: 0, edgeLabel: edgeLabel, edge: e, rank: vRank);
    dummy = util.addDummyNode(g, Dummy.edge, attrs, "_d");
    if (vRank == labelRank) {
      attrs.width = edgeLabel.width!;
      attrs.height = edgeLabel.height!;
      attrs.dummy = Dummy.edgeLabel;
      attrs.labelPos = edgeLabel.labelPos;
    }
    g.setEdge(v, dummy, EdgeAttr(weight: edgeLabel.weight), name);
    if (i == 0) {
      g.attr()!.dummyChains!.add(dummy);
    }
    v = dummy;
  }
  g.setEdge(v, w, EdgeAttr(weight: edgeLabel!.weight), name);
}

void undo(LayoutGraph g) {
  for (var v in g.attr()!.dummyChains!) {
    var node = g.node(v)!;
    final origLabel = node.edgeLabel!;
    String w;
    g.setEdge(node.edge!, origLabel);

    while (node.dummy != null) {
      w = g.successors(v)![0];
      g.removeNode(v);
      origLabel.points!.add(Point(node.x!, node.y!));
      if (node.dummy == Dummy.edgeLabel) {
        origLabel.x = node.x;
        origLabel.y = node.y;
        origLabel.width = node.width;
        origLabel.height = node.height;
      }
      v = w;
      node = g.node(v)!;
    }
  }
}
