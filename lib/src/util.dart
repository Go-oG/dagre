import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:dart_dagre/src/graph/graph.dart';
import 'package:dart_dagre/src/model/array.dart';
import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/model/graph_rect.dart';
import 'package:dart_dagre/src/util/list_util.dart';
import 'package:dart_dagre/src/util/util.dart';
import 'package:flutter/widgets.dart';

String addDummyNode(Graph g, Dummy type, NodeAttr attrs, String? name) {
  final prefix = name ?? '';
  var v = prefix;
  while (g.hasNode(v)) {
    v = uniqueId(prefix);
  }
  attrs.dummy = type;
  g.setNode(v, attrs);
  return v;
}

LayoutGraph simplify(LayoutGraph g) {
  var simplified = LayoutGraph();
  simplified.setGraph(g.attr());

  for (var v in g.nodes()) {
    simplified.setNode(v, g.node(v));
  }

  for (var e in g.edges()) {
    final simpleLabel = simplified.edge(e.v, e.w) ?? EdgeAttr(weight: 0, minLen: 1);
    final label = g.edge(e)!;

    final p = EdgeAttr(
      weight: simpleLabel.weight! + label.weight!,
      minLen: math.max(simpleLabel.minLen!, label.minLen!),
    );
    simplified.setEdge(e.v, e.w, p);
  }
  return simplified;
}

LayoutGraph asNonCompoundGraph(LayoutGraph g) {
  final simplified = LayoutGraph(multigraph: g.multigraph);
  simplified.setGraph(g.attr());
  for (var v in g.nodes()) {
    var children = g.children(v);
    if (children.isEmpty) {
      simplified.setNode(v, g.node(v));
    }
  }
  for (var e in g.edges()) {
    simplified.setEdge(e, g.edge(e));
  }
  return simplified;
}

Map<String, Map<String, double>> successorWeights(LayoutGraph g) {
  var weightMap = g.nodes().map((v) {
    Map<String, double> sucs = {};
    g.outEdges(v)?.forEach((e) {
      var v = sucs[e.w] ?? 0;
      sucs[e.w] = v + g.edge(e)!.weight!;
    });
    return sucs;
  }).toList();
  return zipObject(g.nodes(), weightMap);
}

Map<String, Map<String, double>> predecessorWeights(LayoutGraph g) {
  var weightMap = g.nodes().map((v) {
    Map<String, double> preds = {};
    g.inEdges(v)?.forEach((e) {
      var v = preds[e.v] ?? 0;
      preds[e.v] = v + g.edge(e)!.weight!;
    });
    return preds;
  }).toList();
  return zipObject(g.nodes(), weightMap);
}

Point intersectRect(GraphRect rect, Point point) {
  var x = rect.x;
  var y = rect.y;
  var dx = point.x - x;
  var dy = point.y - y;
  var w = rect.width / 2;
  var h = rect.height / 2;

  if (dx == 0 && dy == 0) {
    throw FlutterError("Not possible to find intersection inside of the rectangle");
  }

  double sx, sy;
  if (dy.abs() * w > dx.abs() * h) {
    if (dy < 0) {
      h = -h;
    }
    sx = h * dx / dy;
    sy = h;
  } else {
    if (dx < 0) {
      w = -w;
    }
    sx = w;
    sy = w * dy / dx;
  }
  return Point(x + sx, y + sy);
}

List<List<String>> buildLayerMatrix(LayoutGraph g) {
  Map<int, Array<String>> layering = {};

  int v = maxRank(g)! + 1;
  for (int i = 0; i < v; i++) {
    layering[i] = Array();
  }
  for (var v in g.nodes()) {
    var node = g.node(v)!;
    int? rank = node.rank?.toInt();
    if (rank != null) {
      if (layering[rank] == null) {
        layering[rank] = Array();
      }
      layering[rank]![node.order!] = v;
    }
  }
  List<List<String>> rl = [];
  List<int> keyList = layering.keys.toList()..sort();
  for (var key in keyList) {
    rl.add(layering[key]!.toList());
  }
  return rl;
}

void normalizeRanks(LayoutGraph g) {
  var nodeRanks = g.nodes().map((v) {
    var rank = g.node(v)?.rank;
    if (rank == null) {
      return double.maxFinite;
    }
    return rank;
  }).toList();

  var minV = min(nodeRanks)!.toInt();
  for (var v in g.nodes()) {
    var node = g.node(v)!;
    if (node.rank != null) {
      node.rank = node.rank! - minV;
    }
  }
}

void removeEmptyRanks(LayoutGraph g) {
  List<int> rankList = g.nodes().map((p) => g.node(p)!.rank?.toInt()).nonNulls.toList();
  int offset = rankList.minOrNull ?? 0;
  Array<List<String>> layers = Array();
  for (var v in g.nodes()) {
    final nodeRank = g.node(v)!.rank;
    if (nodeRank == null) {
      continue;
    }
    final rank = (nodeRank - offset).toInt();
    if (!layers.has(rank)) {
      layers[rank] = [];
    }
    layers[rank]!.add(v);
  }

  var delta = 0;
  var nodeRankFactor = g.attr()!.nodeRankFactor!;

  layers.forEach((vs, i) {
    if ((vs == null || vs.isEmpty) && i % nodeRankFactor != 0) {
      --delta;
    } else if (vs != null && delta != 0) {
      for (var v in vs) {
        var p = g.node(v)!;
        p.rank = p.rank! + delta;
      }
    }
  });
}

String addBorderNode(LayoutGraph g, [String? prefix, int? rank, int? order]) {
  var np = NodeAttr(width: 0, height: 0);

  if (rank != null) {
    np.rank = rank;
  }
  if (order != null) {
    np.order = order;
  }
  return addDummyNode(g, Dummy.border, np, prefix);
}

int? maxRank(LayoutGraph g) {
  return max(
    g.nodes().map2((v, i) {
      num? r = g.node(v)?.rank;
      r ??= double.minPositive;
      return r;
    }),
  )?.toInt();
}

PartitionResult<T> partition<T>(List<T> collection, bool Function(T) fn) {
  PartitionResult<T> split = PartitionResult();
  for (var value in collection) {
    if (fn(value)) {
      split.lhs.add(value);
    } else {
      split.rhs.add(value);
    }
  }
  return split;
}

Map<String, Map<String, double>> zipObject(List<String> props, List<Map<String, double>> values) {
  Map<String, Map<String, double>> result = {};
  int i = 0;
  for (var item in props) {
    result[item] = values[i];
    i++;
  }
  return result;
}

int compareByOldOrder(NodeCollection oldNodes, NodeAttr nodeA, NodeAttr nodeB) {
  final edgeA = nodeA.edge;
  final edgeB = nodeB.edge;
  if (oldNodes == null ||
      nodeA.dummy != Dummy.edge ||
      nodeB.dummy != Dummy.edge ||
      edgeA == null ||
      edgeB == null ||
      !oldNodes.containsKey(edgeA.v) ||
      !oldNodes.containsKey(edgeB.v) ||
      !oldNodes.containsKey(edgeA.w) ||
      !oldNodes.containsKey(edgeB.w)) {
    return 0;
  }

  final isForward = edgeA.w != edgeB.w;
  final endpoint = isForward ? edgeA.v : edgeA.w;
  final endpointRank = oldNodes[endpoint]?.rank;
  if (endpointRank == null) {
    return 0;
  }
  final targetRank = endpointRank + (isForward ? 1 : -1);

  MapEntry<String, NodeAttr>? oldA;
  MapEntry<String, NodeAttr>? oldB;
  for (var entry in oldNodes.entries) {
    final edge = entry.value.edge;
    if (edge == null || entry.value.rank != targetRank) {
      continue;
    }
    if (edge.v == edgeA.v && edge.w == edgeA.w) {
      oldA = entry;
    }
    if (edge.v == edgeB.v && edge.w == edgeB.w) {
      oldB = entry;
    }
  }
  final orderA = oldA?.value.order;
  final orderB = oldB?.value.order;
  if (orderA == null || orderB == null) {
    return 0;
  }
  return orderA - orderB;
}
