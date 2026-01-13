import 'package:dart_dagre/src/model/common.dart';

import '../util.dart' as util;
import '../util/list_util.dart';
import 'bk.dart';

void position(LayoutGraph graph, [List<String>? corePath]) {
  final g = util.asNonCompoundGraph(graph);
  positionY(g);
  Map<String, double> list = positionX(g, corePath);
  for (var item in list.entries) {
    var x = item.key;
    var v = item.value;
    g.node(x)?.x = v;
  }
}

void positionY(LayoutGraph g) {
  final layering = util.buildLayerMatrix(g);
  final rankSep = g.attr()!.rankSep!;
  final rankAlign = g.attr()?.rankAlign;

  num prevY = 0;
  for (var layer in layering) {
    final maxHeight = max<num>(layer.map((v) => g.node(v)?.height ?? 0)) ?? 0;

    for (var v in layer) {
      final node = g.node(v)!;
      if (rankAlign == RankAlign.top) {
        node.y = prevY + node.height / 2;
      } else if (rankAlign == RankAlign.bottom) {
        node.y = prevY + maxHeight - node.height / 2;
      } else {
        node.y = prevY + maxHeight / 2;
      }
    }
    prevY += maxHeight + rankSep;
  }
}
