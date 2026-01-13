import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/rank/util.dart' as ru;

import 'feasible_tree.dart' as ft;
import 'network_simplex.dart';

void rankFun(LayoutGraph graph) {
  final graphLabel = graph.attr();
  final rankerFunction = graphLabel?.rankerFunction;

  if (rankerFunction != null) {
    rankerFunction(graph);
    return;
  }
  final ranker = graphLabel?.ranker;
  if (ranker == Ranker.none) {
    return;
  }
  if (ranker == Ranker.tightTree) {
    _tightTreeRanker(graph);
    return;
  }
  if (ranker == Ranker.longestPath) {
    ru.longestPath(graph);
    return;
  }
  _networkSimplexRanker(graph);
}

void _tightTreeRanker(LayoutGraph g) {
  ru.longestPath(g);
  ft.feasibleTree(g);
}

void _networkSimplexRanker(LayoutGraph g) {
  networkSimplex(g);
}
