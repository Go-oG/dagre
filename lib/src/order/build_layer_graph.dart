import '../graph/graph.dart';
import '../model/common.dart';
import '../util/util.dart';

class LayerGraphLabel {
  String root;

  LayerGraphLabel(this.root);
}

Graph<LayerGraphLabel, NodeAttr, EdgeAttr> buildLayerGraph(
  LayoutGraph graph,
  int rank,
  Relationship ship, [
  List<String>? nodesWithRank,
]) {
  nodesWithRank ??= graph.nodes().toList();

  String root = _createRootNode(graph);
  final result = Graph<LayerGraphLabel, NodeAttr, EdgeAttr>(compound: true);
  result.setGraph(LayerGraphLabel(root));
  result.setDefaultNodeLabel((v) {
    return graph.node(v);
  });

  for (var v in nodesWithRank) {
    final label = graph.node(v)!;
    String? parent = graph.parent(v);
    if (label.rank == rank ||
        (label.minRank != null && label.maxRank != null && label.minRank! <= rank && rank <= label.maxRank!)) {
      result.setNode(v);
      result.setParent(v, parent ?? root);
      List<Edge> tmpList = (ship == Relationship.inEdges ? graph.inEdges(v) : graph.outEdges(v)) ?? [];

      for (var e in tmpList) {
        String u = e.v == v ? e.w : e.v;
        final edge = result.edge(u, v);
        num weight = edge?.weight ?? 0;
        result.setEdge(u, v, EdgeAttr()..weight = (graph.edge(e)!.weight! + weight));
      }

      if (label.minRank != null) {
        final ps = NodeAttr();
        ps.borderLeft = [label.borderLeft![rank]];
        ps.borderRight = [label.borderRight![rank]];
        result.setNode(v, ps);
      }
    }
  }
  return result;
}

String _createRootNode(Graph g) {
  String v = uniqueId('_root');
  while (g.hasNode(v)) {
    v = uniqueId('_root');
  }
  return v;
}
