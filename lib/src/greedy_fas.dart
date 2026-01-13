import 'dart:math' as math;

import 'package:dart_dagre/src/graph/graph.dart';
import 'package:dart_dagre/src/util/list_util.dart';
import 'package:dart_dagre/src/util/util.dart';

import 'data.dart';

double Function(Edge) defaultWeightFun = (a) => 1;

List<Edge> greedyFAS(Graph g, double Function(Edge)? weightFn) {
  if (g.nodeCount() <= 1) {
    return [];
  }
  final state = _buildState(g, weightFn ?? defaultWeightFun);

  final results = _doGreedyFAS(state.graph, state.buckets, state.zeroIdx);

  List<Edge> rl = [];
  for (var e in results) {
    rl.addAll(g.outEdges(e.v, e.w) ?? []);
  }
  return rl;
}

List<Edge> _doGreedyFAS(Graph g, List<LinkedList> buckets, int zeroIdx) {
  List<Edge> results = [];
  final sources = buckets[buckets.length - 1];
  final sinks = buckets[0];
  FASEntry? entry;
  while (g.nodeCount() > 0) {
    while ((entry = sinks.dequeue() as FASEntry?) != null) {
      _removeNode(g, buckets, zeroIdx, entry!, false);
    }
    while ((entry = sources.dequeue() as FASEntry?) != null) {
      _removeNode(g, buckets, zeroIdx, entry!, false);
    }
    if (g.nodeCount() > 0) {
      for (var i = buckets.length - 2; i > 0; --i) {
        if (i >= buckets.length) {
          entry = null;
        } else {
          entry = buckets[i].dequeue() as FASEntry?;
        }
        if (entry != null) {
          results = results.concat(
            _removeNode(g, buckets, zeroIdx, entry, true),
          );
          break;
        }
      }
    }
  }
  return results;
}

List<Edge>? _removeNode(
  Graph graph,
  List<LinkedList> buckets,
  int zeroIdx,
  FASEntry entry, [
  bool collectPredecessors = false,
]) {
  final List<Edge> collected = [];
  final List<Edge>? results = collectPredecessors ? collected : null;

  graph.inEdges(entry.v)?.forEach((edge) {
    final weight = graph.edge(edge) as num;
    final uEntry = graph.node(edge.v) as FASEntry;
    if (collectPredecessors) {
      collected.add(Edge(v: edge.v, w: edge.w));
    }

    uEntry.outValue -= weight;
    _assignBucket(buckets, zeroIdx, uEntry);
  });

  graph.outEdges(entry.v)?.forEach((e) {
    final weight = graph.edge(e) as num;
    final w = e.w;
    final wEntry = graph.node(w) as FASEntry;
    wEntry.inValue -= weight;
    _assignBucket(buckets, zeroIdx, wEntry);
  });
  graph.removeNode(entry.v);
  return results;
}

_FASState _buildState(Graph g, double Function(Edge) weightFn) {
  final fasGraph = Graph();
  double maxIn = 0;
  double maxOut = 0;
  for (var v in g.nodes()) {
    fasGraph.setNode(v, FASEntry(v: v, inValue: 0, outValue: 0));
  }

  for (var e in g.edges()) {
    final prevWeight = (fasGraph.edge(e.v, e.w) as num?) ?? 0;
    final weight = weightFn.call(e);
    final edgeWeight = prevWeight + weight;
    fasGraph.setEdge(e.v, e.w, edgeWeight);

    final vNode = fasGraph.node(e.v) as FASEntry;
    final wNode = fasGraph.node(e.w) as FASEntry;

    maxOut = math.max(maxOut, vNode.outValue += weight);
    maxIn = math.max(maxIn, wNode.inValue += weight);
  }

  List<LinkedList> buckets = List.from(
    range(0, (maxOut + maxIn + 3).toInt()).map((e) {
      return LinkedList();
    }),
  );

  final zeroIdx = (maxIn + 1).toInt();

  for (var v in fasGraph.nodes()) {
    _assignBucket(buckets, zeroIdx, fasGraph.node(v));
  }

  return _FASState(graph: fasGraph, buckets: buckets, zeroIdx: zeroIdx);
}

void _assignBucket(List<LinkedList> buckets, int zeroIdx, FASEntry entry) {
  if (entry.outValue == 0) {
    buckets[0].enqueue(entry);
  } else if (entry.inValue == 0) {
    buckets[buckets.length - 1].enqueue(entry);
  } else {
    buckets[(entry.outValue - entry.inValue + zeroIdx).toInt()].enqueue(entry);
  }
}

class FASEntry extends ListNode {
  String v;
  num inValue;
  num outValue;

  FASEntry({required this.v, required this.inValue, required this.outValue});
}

class _FASState {
  Graph graph;
  List<LinkedList> buckets;
  int zeroIdx;

  _FASState({
    required this.graph,
    required this.buckets,
    required this.zeroIdx,
  });
}
