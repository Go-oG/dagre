import 'package:dart_dagre/src/graph/graph.dart';
import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/util/util.dart';

import 'greedy_fas.dart';

void run(LayoutGraph graph, [LayoutGraph? oldGraph]) {
  double Function(Edge) weightFn(LayoutGraph g2) {
    return (e) {
      return g2.edge(e)!.weight!;
    };
  }

  List<Edge> fas = (graph.attr()?.acyclicer == Acyclicer.greedy
      ? greedyFAS(graph, weightFn(graph))
      : dfsFAS(graph, oldGraph));
  for (var e in fas) {
    final label = graph.edge(e)!;
    graph.removeEdge(e);
    label.forwardName = e.name;
    label.reversed = true;
    graph.setEdge(e.w, e.v, label, uniqueId("rev"));
  }
}

List<Edge> dfsFAS(LayoutGraph g, [LayoutGraph? oldGraph]) {
  final List<Edge> fas = [];
  final Map<String, bool> stack = {};
  final Map<String, bool> visited = {};
  final sourceNodes = g.sources().toSet();

  void dfs(String v) {
    if (visited.containsKey(v)) {
      return;
    }
    visited[v] = true;
    stack[v] = true;
    g.outEdges(v)?.forEach((e) {
      if (stack.containsKey(e.w)) {
        fas.add(e);
      } else {
        dfs(e.w);
      }
    });
    stack.remove(v);
  }

  bool isReachedFromStartWithoutEdge(String node, Edge ignoredEdge) {
    final localVisited = <String>{};

    bool reverseDfs(String v) {
      if (sourceNodes.contains(v)) {
        return true;
      }
      localVisited.add(v);
      for (var edge in g.inEdges(v) ?? <Edge>[]) {
        if (edge.v == ignoredEdge.v &&
            edge.w == ignoredEdge.w &&
            edge.name == ignoredEdge.name) {
          continue;
        }
        if (localVisited.add(edge.v) && reverseDfs(edge.v)) {
          return true;
        }
      }
      return false;
    }

    return reverseDfs(node);
  }

  void dfsDynamic(String v) {
    if (visited.containsKey(v)) {
      return;
    }
    visited[v] = true;
    stack[v] = true;
    for (var edge in g.outEdges(v) ?? <Edge>[]) {
      final oldSourceRank = oldGraph?.node(edge.v)?.rank;
      final oldTargetRank = oldGraph?.node(edge.w)?.rank;
      final reversesOldDirection =
          oldSourceRank != null &&
          oldTargetRank != null &&
          oldSourceRank > oldTargetRank;
      if (stack.containsKey(edge.w) ||
          (reversesOldDirection &&
              isReachedFromStartWithoutEdge(edge.w, edge))) {
        fas.add(edge);
      } else {
        dfsDynamic(edge.w);
      }
    }
    stack.remove(v);
  }

  final dfsFn = oldGraph == null ? dfs : dfsDynamic;
  g.sources().forEach(dfsFn);
  g.nodes().forEach(dfsFn);
  return fas;
}

void undo(LayoutGraph g) {
  for (var e in g.edges()) {
    final label = g.edge(e)!;
    if (label.reversed == true) {
      g.removeEdge(e);
      final name = label.forwardName;
      label.reversed = null;
      label.forwardName = null;
      g.setEdge(e.w, e.v, label, name);
    }
  }
}
