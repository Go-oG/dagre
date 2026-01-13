import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/order/model.dart';
import 'package:dart_dagre/src/order/resolve_conflicts.dart';
import 'package:dart_dagre/src/order/sort.dart';
import 'package:dart_dagre/src/util/list_util.dart';

import '../graph/graph.dart';
import 'barycenter.dart';
import 'build_layer_graph.dart';

SortSubgraphResult sortSubgraph(
  Graph<LayerGraphLabel, NodeAttr, EdgeAttr> graph,
  String v,
  Graph constraintGraph, [
  Object? oldNodesOrBias,
  bool? biasRight,
]) {
  NodeCollection oldNodes;
  if (oldNodesOrBias is bool) {
    biasRight = oldNodesOrBias;
  } else if (oldNodesOrBias is Map<String, NodeAttr>?) {
    oldNodes = oldNodesOrBias;
  }
  List<String> movable = graph.children(v);
  final node = graph.node(v);
  String? bl = node?.borderLeft?.firstOrNull;
  String? br = node?.borderRight?.firstOrNull;

  final Map<String, OrderResult> subgraphs = {};

  if (bl != null) {
    movable = movable.filter((w) {
      return w != bl && w != br;
    });
  }

  final baryCenters = barycenter(graph, movable);
  for (var entry in baryCenters) {
    var list = graph.children(entry.v);
    if (list.isNotEmpty) {
      var subgraphResult = sortSubgraph(graph, entry.v, constraintGraph, oldNodes, biasRight);
      subgraphs[entry.v] = subgraphResult;
      if (subgraphResult.barycenter != null) {
        _mergeBaryCenters(entry, subgraphResult);
      }
    }
  }

  final entries = resolveConflicts(baryCenters, constraintGraph);
  _expandSubgraphs(entries, subgraphs);
  final reversedPairs = <String, OrderEntry>{};
  var usedBias = false;
  for (var i = 0; i < entries.length; i++) {
    for (var j = i + 1; j < entries.length; j++) {
      final entryI = entries[i];
      final entryJ = entries[j];
      if (entryI.barycenter == null ||
          entryJ.barycenter == null ||
          entryI.barycenter == 0 ||
          entryJ.barycenter == 0 ||
          entryI.barycenter != entryJ.barycenter) {
        continue;
      }
      final nameI = entryI.vs.firstOrNull;
      final nameJ = entryJ.vs.firstOrNull;
      if (nameI == null || nameJ == null) {
        continue;
      }
      final nodeI = graph.node(nameI);
      final nodeJ = graph.node(nameJ);
      final edgeI = nodeI?.edge;
      final edgeJ = nodeJ?.edge;
      if (nodeI?.dummy == Dummy.edge &&
          nodeJ?.dummy == Dummy.edge &&
          edgeI != null &&
          edgeJ != null &&
          edgeI.v == edgeJ.v &&
          edgeI.w == edgeJ.w) {
        if (nodeI?.edgeLabel?.reversed == true) {
          reversedPairs[nameJ] = entryI;
          entries.removeAt(i);
          i--;
          break;
        } else {
          reversedPairs[nameI] = entryJ;
          entries.removeAt(j);
          j--;
        }
      } else {
        usedBias = true;
      }
    }
  }

  final sorted = sort(entries, reversedPairs, oldNodes, graph, biasRight ?? false);
  final result = SortSubgraphResult(
    vs: sorted.vs,
    barycenter: sorted.barycenter,
    weight: sorted.weight,
    usedBias: usedBias,
  );
  if (bl != null && br != null) {
    result.vs = [bl, ...result.vs, br];

    final blPredecessors = graph.predecessors(bl);

    if (blPredecessors != null && blPredecessors.isNotEmpty) {
      final blPred = graph.node(graph.predecessors(bl)!.first)!;
      final brPredecessors = graph.predecessors(br);
      final brPred = graph.node(brPredecessors!.first)!;
      if (result.barycenter == null) {
        result.barycenter = 0;
        result.weight = 0;
      }
      result.barycenter = (result.barycenter! * result.weight! + blPred.order! + brPred.order!) / (result.weight! + 2);
      result.weight = result.weight! + 2;
    }
  }
  return result;
}

void _expandSubgraphs(List<OrderEntry> entries, Map<String, OrderResult> subgraphs) {
  for (var entry in entries) {
    List<String> rl = [];
    for (var v in entry.vs) {
      if (subgraphs[v] != null) {
        rl.addAll(subgraphs[v]!.vs);
      } else {
        rl.add(v);
      }
    }
    entry.vs = rl;
  }
}

void _mergeBaryCenters(BarycenterEntry target, OrderResult other) {
  if (target.baryCenter != null) {
    target.baryCenter =
        (target.baryCenter! * target.weight! + other.barycenter! * other.weight!) / (target.weight! + other.weight!);
    target.weight = target.weight! + other.weight!;
  } else {
    target.baryCenter = other.barycenter;
    target.weight = other.weight;
  }
}
