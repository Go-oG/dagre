import 'package:dart_dagre/src/order/sort_subgraph.dart';
import 'package:dart_dagre/src/util/list_util.dart';

import '../graph/graph.dart';
import '../model/common.dart';
import '../util.dart' as util;
import '../util/util.dart';
import 'add_subgraph_constraints.dart';
import 'build_layer_graph.dart';
import 'cross_count.dart';
import 'init_order.dart';

void order(LayoutGraph g, [OrderOptions opts = const OrderOptions(), NodeCollection oldNodes]) {
  var fun = opts.customOrder;
  if (fun != null) {
    fun.call(g, order);
    return;
  }

  var maxRank = util.maxRank(g)!;
  final downLayerGraphs = _buildLayerGraphs(g, range(1, maxRank + 1), Relationship.inEdges);
  final upLayerGraphs = _buildLayerGraphs(g, range(maxRank - 1, -1, -1), Relationship.outEdges);

  List<List<String>> layering = initOrder(g, oldNodes);
  _assignOrder(g, layering);

  if (opts.disableOptimalOrderHeuristic) {
    return;
  }
  num bestCC = double.infinity;
  List<List<String>> best = [];

  List<OrderConstraint> constraints = opts.constraints ?? [];

  for (int i = 0, lastBest = 0; lastBest < 4; ++i, ++lastBest) {
    _sweepLayerGraphs((i % 2) != 0 ? downLayerGraphs : upLayerGraphs, i % 4 >= 2, constraints, oldNodes);
    layering = util.buildLayerMatrix(g);
    var cc = crossCount(g, layering);
    if (cc < bestCC) {
      lastBest = 0;
      best = List.from(layering);
      bestCC = cc;
    } else if (cc == bestCC) {
      best = _copyList(layering);
    }
  }
  _assignOrder(g, best);
}

List<Graph<LayerGraphLabel, NodeAttr, EdgeAttr>> _buildLayerGraphs(LayoutGraph g, List<int> ranks, Relationship ship) {
  Map<int, List<String>> nodesByRank = {};

  void addNodeToRank(num rank, String node) {
    if (!nodesByRank.containsKey(rank)) {
      nodesByRank[rank.toInt()] = [];
    }
    nodesByRank[rank]!.add(node);
  }

  for (var v in g.nodes()) {
    final node = g.node(v)!;
    if (node.rank != null) {
      addNodeToRank(node.rank!, v);
    }
    if (node.minRank != null && node.maxRank != null) {
      for (var r = node.minRank!; r <= node.maxRank!; r++) {
        if (r != node.rank) {
          addNodeToRank(r, v);
        }
      }
    }
  }

  return ranks.map((rank) {
    return buildLayerGraph(g, rank, ship, nodesByRank[rank] ?? <String>[]);
  }).toList();
}

void _sweepLayerGraphs(
  List<Graph<LayerGraphLabel, NodeAttr, EdgeAttr>> layerGraphs,
  bool switchBias,
  List<OrderConstraint> constraints,
  NodeCollection oldNodes,
) {
  var biasRight = true;
  var cg = Graph();
  for (var lg in layerGraphs) {
    for (var con in constraints) {
      cg.setEdge(con.left, con.right);
    }
    String root = (lg.attr() as dynamic).root;

    final sorted = sortSubgraph(lg, root, cg, oldNodes, biasRight);
    if (switchBias && sorted.usedBias) {
      biasRight = !biasRight;
    }
    sorted.vs.each((v, i) {
      lg.node(v)!.order = i;
    });
    addSubgraphConstraints(lg, cg, sorted.vs);
  }
}

void _assignOrder(LayoutGraph g, List<List<String>> layering) {
  for (var layer in layering) {
    layer.each((v, i) {
      g.node(v)!.order = i;
    });
  }
}

List<List<String>> _copyList(List<List<String>> list) {
  List<List<String>> rl = [];
  for (var ele in list) {
    rl.add(List.from(ele));
  }
  return rl;
}

class OrderOptions {
  final CustomOrder? customOrder;
  final bool disableOptimalOrderHeuristic;
  final List<OrderConstraint>? constraints;

  const OrderOptions({this.customOrder, this.disableOptimalOrderHeuristic = false, this.constraints});
}
