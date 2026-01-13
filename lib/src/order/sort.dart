import 'package:collection/collection.dart';
import 'package:dart_dagre/src/order/model.dart';
import 'package:dart_dagre/src/util.dart' as util;

import '../graph/graph.dart';
import '../model/common.dart';

OrderResult sort(
  List<OrderEntry> entries, [
  Object? reversedPairsOrBias,
  NodeCollection oldNodes,
  Graph? graph,
  bool biasRight = false,
]) {
  var reversedPairs = <String, OrderEntry>{};
  if (reversedPairsOrBias is bool) {
    biasRight = reversedPairsOrBias;
  } else if (reversedPairsOrBias is Map<String, OrderEntry>) {
    reversedPairs = reversedPairsOrBias;
  }
  final parts = util.partition(entries, (entry) {
    return entry.barycenter != null;
  });
  List<OrderEntry> sortable = parts.lhs;
  List<OrderEntry> unsortable = parts.rhs
    ..sort((a, b) {
      return b.i.compareTo(a.i);
    });

  List<List<String>> vs = [];
  num sum = 0, weight = 0;
  int vsIndex = 0;

  sortable.sort(_compareWithOldOrder(graph, oldNodes, biasRight));
  for (var entry in reversedPairs.entries) {
    final index = sortable.indexWhere((item) => item.vs.firstOrNull == entry.key);
    sortable.insert(index + 1, entry.value);
  }
  vsIndex = _consumeUnsortable(vs, unsortable, vsIndex);
  for (var entry in sortable) {
    vsIndex += entry.vs.length;
    vs.add(entry.vs);
    sum += entry.barycenter! * entry.weight!;
    weight += entry.weight!;
    vsIndex = _consumeUnsortable(vs, unsortable, vsIndex);
  }
  final result = OrderResult(vs: vs.flattenedToList);
  if (weight != 0) {
    result.barycenter = sum / weight;
    result.weight = weight.toDouble();
  }
  return result;
}

int _consumeUnsortable(List<List<String>> vs, List<OrderEntry> unsortable, int index) {
  OrderEntry? last;
  while (unsortable.isNotEmpty && (last = unsortable.last).i <= index) {
    unsortable.removeLast();
    vs.add(last.vs);
    index++;
  }
  return index;
}

int Function(OrderEntry, OrderEntry) _compareWithOldOrder(Graph? graph, NodeCollection oldNodes, bool bias) {
  return (entryV, entryW) {
    if (entryV.barycenter! < entryW.barycenter!) {
      return -1;
    } else if (entryV.barycenter! > entryW.barycenter!) {
      return 1;
    }
    final nodeVId = entryV.vs.firstOrNull;
    final nodeWId = entryW.vs.firstOrNull;
    if (graph != null && nodeVId != null && nodeWId != null) {
      final nodeV = graph.node(nodeVId);
      final nodeW = graph.node(nodeWId);
      if (nodeV is NodeAttr && nodeW is NodeAttr) {
        final oldOrder = util.compareByOldOrder(oldNodes, nodeV, nodeW);
        if (oldOrder != 0) {
          return oldOrder;
        }
      }
    }
    return !bias ? entryV.i - entryW.i : entryW.i - entryV.i;
  };
}
