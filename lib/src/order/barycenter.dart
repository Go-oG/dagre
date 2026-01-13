import 'package:dart_dagre/src/model/common.dart';

import '../graph/graph.dart';
import 'build_layer_graph.dart';
import 'model.dart';

List<BarycenterEntry> barycenter(Graph<LayerGraphLabel, NodeAttr, EdgeAttr> graph, List<String> movable) {
  return List.from(
    movable.map((v) {
      List<Edge>? inV = graph.inEdges(v);
      if (inV == null || inV.isEmpty) {
        return BarycenterEntry(v: v);
      }

      Map<String, num> acc = {'sum': 0, 'weight': 0};
      for (int i = 0; i < inV.length; i++) {
        final item = inV[i];
        final edge = graph.edge(item)!;
        final nodeU = graph.node(item.v)!;
        num sum = acc['sum']! + (edge.weight! * nodeU.order!);
        num weight = acc['weight']! + edge.weight!;
        acc = {'sum': sum, 'weight': weight};
      }

      final p = BarycenterEntry(v: v);
      p.baryCenter = acc['sum']! / acc['weight']!;
      p.weight = acc['weight']!.toDouble();
      return p;
    }),
  );
}
