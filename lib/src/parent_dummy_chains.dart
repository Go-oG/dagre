import 'dart:math' as math;

import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/util/list_util.dart';

void parentDummyChains(LayoutGraph graph) {
  Map<String, PostorderNum> postorderNums = _postorder(graph);
  final dummyChains = graph.attr()?.dummyChains;
  if (dummyChains == null) {
    return;
  }

  for (var v in dummyChains) {
    var node = graph.node(v)!;
    final edgeObj = node.edge!;
    final pathData = _findPath(graph, postorderNums, edgeObj.v, edgeObj.w);
    final path = pathData.path;
    final lca = pathData.lca;
    var pathIdx = 0;
    var pathV = path[pathIdx];
    var ascending = true;

    while (v != edgeObj.w) {
      node = graph.node(v)!;

      if (ascending) {
        while ((pathV = path[pathIdx]) != lca && graph.node(pathV!)!.maxRank! < node.rank!) {
          pathIdx++;
        }

        if (pathV == lca) {
          ascending = false;
        }
      }

      if (!ascending) {
        while (pathIdx < path.length - 1 && graph.node((path[pathIdx + 1])!)!.minRank! <= node.rank!) {
          pathIdx++;
        }
        pathV = path[pathIdx];
      }
      if (pathV != null) {
        graph.setParent(v, pathV);
      }
      v = graph.successors(v)![0];
    }
  }
}

PathData _findPath(LayoutGraph graph, Map<String, PostorderNum> postorderNums, String v, String w) {
  final List<String?> vPath = [];
  final List<String?> wPath = [];
  final low = math.min(postorderNums[v]!.low, postorderNums[w]!.low);
  final lim = math.max(postorderNums[v]!.lim, postorderNums[w]!.lim);
  String? parent;
  parent = v;
  do {
    parent = graph.parent(parent);
    vPath.add(parent);
  } while (parent != null && (postorderNums[parent]!.low > low || lim > postorderNums[parent]!.lim));
  final lca = parent;

  String? wParent = w;
  while ((wParent = graph.parent(wParent)) != lca) {
    wPath.add(wParent);
  }
  return PathData(vPath.concat(wPath.reversed), lca);
}

Map<String, PostorderNum> _postorder(LayoutGraph g) {
  Map<String, PostorderNum> result = {};
  var lim = 0;
  void dfs(String v) {
    var low = lim;
    g.children(v).forEach(dfs);
    result[v] = PostorderNum(low, lim++);
  }

  g.children().forEach(dfs);
  return result;
}

class PathData {
  List<String?> path = [];
  String? lca;

  PathData(this.path, this.lca);
}

class PostorderNum {
  int low;
  int lim;

  PostorderNum(this.low, this.lim);
}
