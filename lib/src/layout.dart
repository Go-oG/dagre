import 'dart:math' as math;

import 'package:dart_dagre/src/acyclic.dart' as acyclic;
import 'package:dart_dagre/src/coordinate_system.dart' as coordinate_system;
import 'package:dart_dagre/src/model/graph_rect.dart';
import 'package:dart_dagre/src/nesting_graph.dart' as nesting_graph;
import 'package:dart_dagre/src/normalize.dart' as normalize;
import 'package:dart_dagre/src/parent_dummy_chains.dart';
import 'package:dart_dagre/src/position/index.dart';
import 'package:dart_dagre/src/rank/index.dart';
import 'package:dart_dagre/src/util.dart' as util;
import 'package:dart_dagre/src/util.dart';
import 'package:dart_dagre/src/util/list_util.dart';

import 'add_border_segments.dart';
import 'graph/graph.dart';
import 'model/common.dart';
import 'order/index.dart';

final Expando<_PreviousLayout> _previousLayouts = Expando<_PreviousLayout>(
  'dagrePreviousLayout',
);

abstract class DagreLayout {
  DagreLayout._();

  static T layout<T extends LayoutGraph>(
    T graph, {
    LayoutOptions config = const LayoutOptions(),
    Object? stateKey,
  }) {
    _recursiveClusterLayout(graph, config, stateKey ?? graph);
    return graph;
  }

  static String? _topLevelChildOf(
    LayoutGraph graph,
    String node,
    String cluster,
  ) {
    String? current = node;
    while (current != null) {
      if (graph.parent(current) == cluster) {
        return current;
      }
      current = graph.parent(current);
    }
    return null;
  }

  static List<String> _allDescendants(LayoutGraph graph, String nodeId) {
    final result = <String>[];
    final queue = graph
        .children(nodeId)
        .where((child) => child != nodeId)
        .toList();
    for (var index = 0; index < queue.length; index++) {
      final current = queue[index];
      result.add(current);
      queue.addAll(graph.children(current).where((child) => child != current));
    }
    return result;
  }

  static void _recursiveClusterLayout(
    LayoutGraph graph,
    LayoutOptions config, [
    Object? stateKey,
  ]) {
    final clusterNodes = graph
        .nodes()
        .where((node) => graph.children(node).isNotEmpty)
        .toList();
    final clusterBounds = <String, _ClusterBounds>{};

    for (var clusterId in clusterNodes) {
      final clusterNode = graph.node(clusterId)!;
      if (clusterNode.rankDir == null) {
        continue;
      }

      final subgraph = LayoutGraph(multigraph: true, compound: true)
        ..setGraph(
          GraphAttr(
            rankDir: clusterNode.rankDir,
            rankSep: clusterNode.rankSep,
            nodeSep: clusterNode.nodeSep,
            align: clusterNode.align,
          ),
        );
      final children = graph.children(clusterId);
      for (var childId in children) {
        subgraph.setNode(childId, graph.node(childId)!.copy());
        final parent = graph.parent(childId);
        if (parent != null &&
            parent != clusterId &&
            children.contains(parent)) {
          subgraph.setParent(childId, parent);
        }
      }

      final proxiedEdges = <String>{};
      for (var edge in graph.edges()) {
        final source = _topLevelChildOf(graph, edge.v, clusterId);
        final target = _topLevelChildOf(graph, edge.w, clusterId);
        if (source != null && target != null && source != target) {
          final key = '$source\x00$target';
          if (proxiedEdges.add(key)) {
            subgraph.setEdge(source, target, graph.edge(edge)!.copy());
          }
        }
      }

      _recursiveClusterLayout(subgraph, config);
      final subLayoutGraph = _buildLayoutGraph(subgraph);
      _runLayout(subLayoutGraph, config);
      _updateInputGraph(subgraph, subLayoutGraph);

      var minX = double.infinity;
      var minY = double.infinity;
      var maxX = double.negativeInfinity;
      var maxY = double.negativeInfinity;
      for (var nodeId in subgraph.nodes()) {
        if (nodeId == clusterId) {
          continue;
        }
        final node = subgraph.node(nodeId)!;
        if (node.x != null && node.y != null) {
          minX = math.min(minX, node.x! - node.width / 2);
          maxX = math.max(maxX, node.x! + node.width / 2);
          minY = math.min(minY, node.y! - node.height / 2);
          maxY = math.max(maxY, node.y! + node.height / 2);
        }
      }
      if (![minX, minY, maxX, maxY].every((value) => value.isFinite)) {
        minX = 0;
        minY = 0;
        maxX = 0;
        maxY = 0;
      }
      clusterBounds[clusterId] = _ClusterBounds(
        minX: minX,
        minY: minY,
        maxX: maxX,
        maxY: maxY,
      );
      clusterNode.clusterSubgraph = subgraph;
    }

    final rawClusterMap = <String, List<String>>{};
    for (var clusterId in clusterNodes) {
      final node = graph.node(clusterId)!;
      if (node.rankDir != null && clusterBounds.containsKey(clusterId)) {
        rawClusterMap[clusterId] = graph
            .children(clusterId)
            .where((child) => child != clusterId)
            .toList();
      }
    }
    final allDirectChildren = rawClusterMap.values
        .expand((value) => value)
        .toSet();
    final clusterChildrenMap = <String, List<String>>{};
    for (var clusterId in rawClusterMap.keys) {
      if (!allDirectChildren.contains(clusterId)) {
        clusterChildrenMap[clusterId] = _allDescendants(graph, clusterId);
      }
    }
    final allIsolatedChildren = clusterChildrenMap.values
        .expand((children) => children)
        .toSet();
    final isolatedChildOwners = <String, String>{};
    for (final entry in clusterChildrenMap.entries) {
      for (final child in entry.value) {
        isolatedChildOwners[child] = entry.key;
      }
    }

    String topLevelNode(String id) {
      return isolatedChildOwners[id] ?? id;
    }

    final savedEdges = <_SavedEdge>[];
    for (var edge in graph.edges()) {
      if (allIsolatedChildren.contains(edge.v) ||
          allIsolatedChildren.contains(edge.w)) {
        savedEdges.add(_SavedEdge(edge, graph.edge(edge)!));
      }
    }

    final savedParents = <String, String?>{};
    for (var nodeId in allIsolatedChildren) {
      savedParents[nodeId] = graph.parent(nodeId);
    }

    final isolatedClusters = <_IsolatedCluster>[];
    for (var entry in clusterChildrenMap.entries) {
      final clusterId = entry.key;
      final children = entry.value;
      final clusterNode = graph.node(clusterId)!;
      final removedNodes = <_RemovedNode>[];
      for (var childId in children) {
        final childNode = graph.node(childId);
        if (childNode == null) {
          continue;
        }
        removedNodes.add(
          _RemovedNode(childId, childNode, savedParents[childId]),
        );
        graph.removeNode(childId);
      }
      final removedEdges = savedEdges
          .where(
            (saved) =>
                children.contains(saved.edge.v) ||
                children.contains(saved.edge.w),
          )
          .toList();
      final bounds = clusterBounds[clusterId]!;
      isolatedClusters.add(
        _IsolatedCluster(
          clusterId: clusterId,
          subgraph: clusterNode.clusterSubgraph!,
          bounds: bounds,
          removedNodes: removedNodes,
          removedEdges: removedEdges,
        ),
      );
      clusterNode.width = bounds.width;
      clusterNode.height = bounds.height;
    }

    final proxyEdges = <Edge>[];
    final proxyEdgeKeys = <String>{};
    for (var saved in savedEdges) {
      final source = topLevelNode(saved.edge.v);
      final target = topLevelNode(saved.edge.w);
      if (source != target && graph.hasNode(source) && graph.hasNode(target)) {
        final key = '$source\x00$target';
        if (proxyEdgeKeys.add(key)) {
          final label = saved.label.copy()
            ..width = 0
            ..height = 0;
          graph.setEdge(source, target, label);
          proxyEdges.add(Edge(v: source, w: target));
        }
      }
    }

    final layoutGraph = _buildLayoutGraph(graph);
    final key = stateKey ?? graph;
    final result = _runLayout(layoutGraph, config, _previousLayouts[key]);
    _previousLayouts[key] = result;
    _updateInputGraph(graph, layoutGraph);

    for (var edge in proxyEdges) {
      if (graph.hasEdge(edge)) {
        graph.removeEdge(edge);
      }
    }

    for (var isolated in isolatedClusters) {
      final clusterNode = graph.node(isolated.clusterId)!;
      final clusterX = clusterNode.x ?? 0;
      final clusterY = clusterNode.y ?? 0;
      final centerX = (isolated.bounds.minX + isolated.bounds.maxX) / 2;
      final centerY = (isolated.bounds.minY + isolated.bounds.maxY) / 2;

      for (var removed in isolated.removedNodes) {
        graph.setNode(removed.id, removed.node);
        if (removed.parent != null) {
          graph.setParent(removed.id, removed.parent);
        }
      }
      for (var saved in isolated.removedEdges) {
        graph.setEdge(saved.edge, saved.label);
      }
      for (var nodeId in isolated.subgraph.nodes()) {
        if (nodeId == isolated.clusterId) {
          continue;
        }
        final subNode = isolated.subgraph.node(nodeId);
        final mainNode = graph.node(nodeId);
        if (subNode?.x != null && subNode?.y != null && mainNode != null) {
          final coords = coordinate_system.toParentCoords(
            subNode!.x!,
            subNode.y!,
            clusterX,
            clusterY,
            centerX,
            centerY,
          );
          mainNode.x = coords[0];
          mainNode.y = coords[1];
        }
      }
      clusterNode.clusterSubgraph = null;
    }

    for (var clusterId in clusterNodes) {
      final node = graph.node(clusterId);
      final bounds = clusterBounds[clusterId];
      final subgraph = node?.clusterSubgraph;
      if (node == null || bounds == null || subgraph == null) {
        continue;
      }
      final centerX = (bounds.minX + bounds.maxX) / 2;
      final centerY = (bounds.minY + bounds.maxY) / 2;
      for (var nodeId in subgraph.nodes()) {
        if (nodeId == clusterId) {
          continue;
        }
        final subNode = subgraph.node(nodeId);
        final mainNode = graph.node(nodeId);
        if (subNode?.x != null && subNode?.y != null && mainNode != null) {
          final coords = coordinate_system.toParentCoords(
            subNode!.x!,
            subNode.y!,
            node.x ?? 0,
            node.y ?? 0,
            centerX,
            centerY,
          );
          mainNode.x = coords[0];
          mainNode.y = coords[1];
        }
      }
      node.clusterSubgraph = null;
    }
  }

  static LayoutGraph _buildLayoutGraph(
    Graph<GraphAttr, NodeAttr, EdgeAttr> inputGraph,
  ) {
    var g = LayoutGraph(multigraph: true, compound: true);
    var graph = inputGraph.attr()!;
    final label = GraphAttr(
      rankSep: 50,
      edgeSep: 20,
      nodeSep: 50,
      rankDir: RankDir.ttb,
      rankAlign: RankAlign.center,
      marginX: 0,
      marginY: 0,
    );
    label.nodeSep = graph.nodeSep ?? 50;
    label.edgeSep = graph.edgeSep ?? 20;
    label.rankSep = graph.rankSep ?? 50;
    label.marginX = graph.marginX ?? 0;
    label.marginY = graph.marginY ?? 0;
    label.acyclicer = graph.acyclicer;
    label.ranker = graph.ranker;
    label.rankerFunction = graph.rankerFunction;
    label.rankDir = graph.rankDir ?? RankDir.ttb;
    label.align = graph.align;
    label.rankAlign = graph.rankAlign ?? RankAlign.center;
    g.setGraph(label);

    for (var v in inputGraph.nodes()) {
      var node = inputGraph.node(v)!;
      var np = NodeAttr(
        width: node.width,
        height: node.height,
        rank: node.rank,
      );
      g.setNode(v, np);
      g.setParent(v, inputGraph.parent(v));
    }
    for (var e in inputGraph.edges()) {
      final ep = _normalizedEdgeLabel(inputGraph.edge(e)!);
      g.setEdge(e, ep);
    }

    return g;
  }

  static _PreviousLayout _runLayout(
    LayoutGraph g,
    LayoutOptions config, [
    _PreviousLayout? previous,
  ]) {
    final oldGraph = config.useDynamic ? previous?.graph : null;
    final oldNodes = config.useDynamic ? previous?.rawNodes : null;
    _makeSpaceForEdgeLabels(g);
    _removeSelfEdges(g);
    acyclic.run(g, oldGraph);
    nesting_graph.run(g);
    rankFun(util.asNonCompoundGraph(g));
    _injectEdgeLabelProxies(g);
    removeEmptyRanks(g);
    nesting_graph.cleanup(g);
    normalizeRanks(g);
    _assignRankMinMax(g);
    _removeEdgeLabelProxies(g);
    normalize.run(g);
    parentDummyChains(g);
    addBorderSegments(g);
    order(
      g,
      OrderOptions(
        customOrder: config.customOrder,
        disableOptimalOrderHeuristic: config.disableOptimalOrderHeuristic,
        constraints: config.constraints,
      ),
      oldNodes,
    );
    _insertSelfEdges(g);
    coordinate_system.adjust(g);
    position(g, config.corePath);
    _positionSelfEdges(g);
    final rawNodes = <String, NodeAttr>{
      for (var nodeId in g.nodes()) nodeId: g.node(nodeId)!.copy(),
    };
    _removeBorderNodes(g);
    normalize.undo(g);
    _fixupEdgeLabelCoords(g);
    coordinate_system.undo(g);
    _translateGraph(g);
    _assignNodeIntersects(g);
    _reversePointsForReversedEdges(g);
    acyclic.undo(g);
    return _PreviousLayout(g, rawNodes);
  }

  static void _updateInputGraph(
    Graph<GraphAttr, NodeAttr, EdgeAttr> inputGraph,
    LayoutGraph layoutGraph,
  ) {
    for (var v in inputGraph.nodes()) {
      var inputLabel = inputGraph.node(v)!;
      var layoutLabel = layoutGraph.node(v)!;

      inputLabel.x = layoutLabel.x!;
      inputLabel.y = layoutLabel.y!;
      inputLabel.order = layoutLabel.order;
      inputLabel.rank = layoutLabel.rank;
      var children = layoutGraph.children(v);
      if (children.isNotEmpty) {
        inputLabel.width = layoutLabel.width;
        inputLabel.height = layoutLabel.height;
      }
    }
    for (var e in inputGraph.edges()) {
      var inputLabel = inputGraph.edge(e)!;
      var layoutLabel = layoutGraph.edge(e)!;

      inputLabel.points = layoutLabel.points;
      if (layoutLabel.x != null) {
        inputLabel.x = layoutLabel.x;
        inputLabel.y = layoutLabel.y;
      }
    }
    final inputGraphLabel = inputGraph.attr()!;
    inputGraphLabel.width = layoutGraph.attr()!.width;
    inputGraphLabel.height = layoutGraph.attr()!.height;
  }

  static void _makeSpaceForEdgeLabels(LayoutGraph g) {
    var graph = g.attr()!;
    graph.rankSep = graph.rankSep! / 2;
    g.edges().each((e, p1) {
      var edge = g.edge(e)!;
      edge.minLen = edge.minLen! * 2;
      if (edge.labelPos != LabelPosition.center) {
        if (graph.rankDir == RankDir.ttb || graph.rankDir == RankDir.btt) {
          edge.width = edge.width! + edge.labelOffset!;
        } else {
          edge.height = edge.height! + edge.labelOffset!;
        }
      }
    });
  }

  static void _injectEdgeLabelProxies(LayoutGraph g) {
    for (var e in g.edges()) {
      var edge = g.edge(e)!;
      bool bw = edge.width != null && edge.width != 0;
      bool bh = edge.height != null && edge.height != 0;
      if (bw && bh) {
        var v = g.node(e.v)!;
        var w = g.node(e.w)!;
        var label = NodeAttr(rank: (w.rank! - v.rank!) / 2 + v.rank!, e: e);
        util.addDummyNode(g, Dummy.edgeProxy, label, "_ep");
      }
    }
  }

  static void _assignRankMinMax(LayoutGraph g) {
    num maxRank = 0;
    for (var v in g.nodes()) {
      var node = g.node(v)!;
      var value = node.borderTop;
      if (value != null) {
        node.minRank = g.node(value)!.rank!.toInt();
        node.maxRank = g.node(node.borderBottom!)!.rank!.toInt();
        maxRank = math.max(maxRank, node.maxRank!);
      }
    }
    g.attr()!.maxRank = maxRank;
  }

  static void _removeEdgeLabelProxies(LayoutGraph g) {
    for (var v in g.nodes()) {
      var node = g.node(v)!;
      if (node.dummy == Dummy.edgeProxy) {
        g.edge(node.e!)!.labelRank = node.rank!.toInt();
        g.removeNode(v);
      }
    }
  }

  static void _translateGraph(LayoutGraph g) {
    var minX = double.maxFinite;
    double maxX = double.negativeInfinity;
    var minY = double.maxFinite;
    double maxY = double.negativeInfinity;
    var graphLabel = g.attr()!;
    var marginX = graphLabel.marginX!;
    var marginY = graphLabel.marginY!;

    void getExtremes(double x, double y, double w, double h) {
      minX = math.min(minX, x - w / 2);
      maxX = math.max(maxX, (x + w / 2));
      minY = math.min(minY, y - h / 2);
      maxY = math.max(maxY, (y + h / 2));
    }

    for (var v in g.nodes()) {
      final node = g.node(v)!;
      getExtremes(node.x!, node.y!, node.width, node.height);
    }

    for (var e in g.edges()) {
      var edge = g.edge(e)!;
      if (edge.x != null) {
        getExtremes(edge.x!, edge.y!, edge.width!, edge.height!);
      }
    }

    minX -= marginX;
    minY -= marginY;

    for (var v in g.nodes()) {
      var node = g.node(v)!;
      node.x = node.x! - minX;
      node.y = node.y! - minY;
    }

    for (var e in g.edges()) {
      var edge = g.edge(e)!;
      (edge.points ?? <Point>[]).each((p, p1) {
        p.x -= minX;
        p.y -= minY;
      });
      if (edge.x != null) {
        edge.x = edge.x! - minX;
      }
      if (edge.y != null) {
        edge.y = edge.y! - minY;
      }
    }
    graphLabel.width = maxX - minX + marginX;
    graphLabel.height = maxY - minY + marginY;
  }

  static void _assignNodeIntersects(LayoutGraph g) {
    for (var e in g.edges()) {
      if (e.v == e.w) {
        continue;
      }
      var edge = g.edge(e)!;
      var nodeV = g.node(e.v)!;
      var nodeW = g.node(e.w)!;
      Point p1, p2;
      List<Point> points = edge.points ??= [];
      if (points.isEmpty) {
        p1 = Point(nodeW.x!, nodeW.y!);
        p2 = Point(nodeV.x!, nodeV.y!);
      } else {
        p1 = points[0];
        p2 = points.last;
      }
      points.insert(
        0,
        util.intersectRect(
          GraphRect(nodeV.x!, nodeV.y!, nodeV.width, nodeV.height),
          p1,
        ),
      );
      points.add(
        util.intersectRect(
          GraphRect(nodeW.x!, nodeW.y!, nodeW.width, nodeW.height),
          p2,
        ),
      );
    }
  }

  static void _fixupEdgeLabelCoords(LayoutGraph g) {
    for (var e in g.edges()) {
      var edge = g.edge(e)!;
      var xValue = edge.x;
      if (xValue != null) {
        if (edge.labelPos == LabelPosition.left ||
            edge.labelPos == LabelPosition.right) {
          edge.width = edge.width! - edge.labelOffset!;
        }

        LabelPosition lp = edge.labelPos!;
        if (lp == LabelPosition.left) {
          edge.x = xValue - (edge.width! / 2 + edge.labelOffset!);
        } else if (lp == LabelPosition.right) {
          edge.x = xValue + (edge.width! / 2 + edge.labelOffset!);
        }
      }
    }
  }

  static void _reversePointsForReversedEdges(LayoutGraph g) {
    for (var e in g.edges()) {
      var edge = g.edge(e)!;
      if (edge.reversed == true) {
        edge.points = (edge.points ?? <Point>[]).reverse2();
      }
    }
  }

  static void _removeBorderNodes(LayoutGraph g) {
    for (var v in g.nodes()) {
      var cl = g.children(v);
      if (cl.isNotEmpty) {
        var node = g.node(v)!;
        var t = g.node(node.borderTop!)!;
        var b = g.node(node.borderBottom!)!;
        var l = g.node(node.borderLeft!.last)!;
        var r = g.node(node.borderRight!.last)!;
        node.width = (r.x! - l.x!).abs();
        node.height = (b.y! - t.y!).abs();
        node.x = l.x! + node.width / 2;
        node.y = t.y! + node.height / 2;
      }
    }

    for (var v in g.nodes()) {
      if (g.node(v)!.dummy == Dummy.border) {
        g.removeNode(v);
      }
    }
  }

  static void _removeSelfEdges(LayoutGraph g) {
    for (var e in g.edges()) {
      if (e.v == e.w) {
        var node = g.node(e.v)!;
        (node.selfEdges ??= <SelfEdgeData>[]).add(SelfEdgeData(e, g.edge(e)!));
        g.removeEdge(e);
      }
    }
  }

  static void _insertSelfEdges(LayoutGraph g) {
    var layers = util.buildLayerMatrix(g);
    for (var layer in layers) {
      var orderShift = 0;
      layer.each((v, i) {
        var node = g.node(v)!;
        node.rank ??= 0;
        node.order = i + orderShift;
        for (SelfEdgeData selfEdge in (node.selfEdges ?? <SelfEdgeData>[])) {
          var np = NodeAttr(
            width: selfEdge.data.width!,
            height: selfEdge.data.height!,
            rank: node.rank,
            order: i + (++orderShift),
            e: selfEdge.e,
            edgeLabel: selfEdge.data,
          );
          util.addDummyNode(g, Dummy.selfEdge, np, "_se");
          if (selfEdge.data.points?.length != 7) {
            selfEdge.data.points = <Point>[
              Point(0, -10),
              Point(0, -10),
              Point(0, 0),
              Point(0, 10),
              Point(0, 10),
              Point(0, 0),
              Point(0, 0),
            ];
          }
        }
        node.selfEdges = null;
      });
    }
  }

  static void _positionSelfEdges(LayoutGraph g) {
    List<Point> selfEdgePoints(
      double x,
      double y,
      double width,
      double height,
    ) {
      final dx = width / 2;
      final dy = height / 2;
      return <Point>[
        Point(x + dx, y - dy),
        Point(x + dx, y - dy),
        Point(x, y),
        Point(x - dx, y + dy),
        Point(x - dx, y + dy),
        Point(x, y),
        Point(x, y),
      ];
    }

    for (var v in g.nodes()) {
      var node = g.node(v)!;
      if (node.dummy == Dummy.selfEdge) {
        final selfNode = g.node(node.e!.v)!;
        final x = selfNode.x?.isFinite == true ? selfNode.x! : 0.0;
        final y = selfNode.y?.isFinite == true ? selfNode.y! : 0.0;
        final width = selfNode.width.isFinite ? selfNode.width : 0.0;
        final height = selfNode.height.isFinite ? selfNode.height : 0.0;
        final nodeX = node.x?.isFinite == true ? node.x! : x;
        final nodeY = node.y?.isFinite == true ? node.y! : y;
        final edgeLabel = node.edgeLabel!;
        edgeLabel.points = selfEdgePoints(nodeX, nodeY, width, height);
        edgeLabel.x = nodeX;
        edgeLabel.y = nodeY;
        g.setEdge(node.e!, edgeLabel);
        g.removeNode(v);
      } else if (node.selfEdges != null) {
        final x = node.x?.isFinite == true ? node.x! : 0.0;
        final y = node.y?.isFinite == true ? node.y! : 0.0;
        final width = node.width.isFinite ? node.width : 0.0;
        final height = node.height.isFinite ? node.height : 0.0;
        for (var selfEdge in node.selfEdges!) {
          if (selfEdge.data.points?.length != 7) {
            selfEdge.data.points = selfEdgePoints(x, y, width, height);
          }
        }
      }
    }
  }
}

EdgeAttr _normalizedEdgeLabel(EdgeAttr value) {
  return EdgeAttr(
    minLen: value.minLen ?? 1,
    width: value.width ?? 0,
    height: value.height ?? 0,
    weight: value.weight ?? 1,
    labelOffset: value.labelOffset ?? 10,
    labelPos: value.labelPos ?? LabelPosition.right,
  );
}

class _ClusterBounds {
  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  const _ClusterBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  double get width => maxX - minX;
  double get height => maxY - minY;
}

class _RemovedNode {
  final String id;
  final NodeAttr node;
  final String? parent;

  const _RemovedNode(this.id, this.node, this.parent);
}

class _SavedEdge {
  final Edge edge;
  final EdgeAttr label;

  const _SavedEdge(this.edge, this.label);
}

class _IsolatedCluster {
  final String clusterId;
  final LayoutGraph subgraph;
  final _ClusterBounds bounds;
  final List<_RemovedNode> removedNodes;
  final List<_SavedEdge> removedEdges;

  const _IsolatedCluster({
    required this.clusterId,
    required this.subgraph,
    required this.bounds,
    required this.removedNodes,
    required this.removedEdges,
  });
}

class _PreviousLayout {
  final LayoutGraph graph;
  final NodeCollection rawNodes;

  const _PreviousLayout(this.graph, this.rawNodes);
}
