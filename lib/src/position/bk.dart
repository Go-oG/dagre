import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:dart_dagre/src/util.dart' as util;
import 'package:dart_dagre/src/util/list_util.dart';

import '../graph/graph.dart';
import '../model/common.dart';
import '../util/util.dart';

typedef Conflicts = Map<String, Map<String, bool>>;

typedef PositionMap = Map<String, double>;
typedef AlignmentResult = ({Map<String, String> root, Map<String, String> align});

typedef XssMap = Map<GraphAlign, PositionMap>;

Conflicts _findType1Conflicts(LayoutGraph graph, List<List<String>> layering) {
  Map<String, Map<String, bool>> conflicts = {};

  List<String> visitLayer(prevLayer, List<String> layer) {
    int k0 = 0;
    int scanPos = 0;
    int prevLayerLength = prevLayer.length;
    var lastNode = layer.last;
    layer.each((v, i) {
      final w = _findOtherInnerSegmentNode(graph, v);
      final int k1 = w != null ? graph.node(w)!.order! : prevLayerLength;
      if (w != null || v == lastNode) {
        layer.sublist(scanPos, i + 1).forEach((scanNode) {
          final preds = graph.predecessors(scanNode);
          if (preds != null) {
            for (var u in preds) {
              final uLabel = graph.node(u)!;
              final uPos = uLabel.order!;
              if ((uPos < k0 || k1 < uPos) && !(uLabel.dummy != null && graph.node(scanNode)?.dummy != null)) {
                _addConflict(conflicts, u, scanNode);
              }
            }
          }
        });
        scanPos = i + 1;
        k0 = k1;
      }
    });
    return layer;
  }

  if (layering.isNotEmpty) {
    layering.reduce(visitLayer);
  }
  return conflicts;
}

Conflicts _findType2Conflicts(LayoutGraph graph, List<List<String>> layering) {
  Map<String, Map<String, bool>> conflicts = {};

  void scan(List<String> south, int southPos, int southEnd, num prevNorthBorder, num nextNorthBorder) {
    range(southPos, southEnd).forEach((i) {
      String? v = south[i];
      if (graph.node(v)?.dummy != null) {
        final preds = graph.predecessors(v);
        if (preds != null) {
          for (var u in preds) {
            final uNode = graph.node(u)!;
            if (uNode.dummy != null && (uNode.order! < prevNorthBorder || uNode.order! > nextNorthBorder)) {
              _addConflict(conflicts, u, v);
            }
          }
        }
      }
    });
  }

  List<String> visitLayer(List<String> north, List<String> south) {
    int prevNorthPos = -1;
    int nextNorthPos = -1;
    int southPos = 0;
    south.each((v, southLookahead) {
      if (Dummy.border == graph.node(v)?.dummy) {
        final predecessors = graph.predecessors(v);
        if (predecessors != null && predecessors.isNotEmpty) {
          final firestPred = predecessors.firstOrNull;
          if (firestPred == null) {
            return;
          }

          nextNorthPos = graph.node(firestPred)!.order!;

          scan(south, southPos, southLookahead, prevNorthPos, nextNorthPos);

          southPos = southLookahead;
          prevNorthPos = nextNorthPos;
        }
      }
      scan(south, southPos, south.length, nextNorthPos, north.length);
    });
    return south;
  }

  if (layering.isNotEmpty) {
    layering.reduce(visitLayer);
  }
  return conflicts;
}

String? _findOtherInnerSegmentNode(LayoutGraph graph, String v) {
  final dummy = graph.node(v)?.dummy;
  if (dummy != null) {
    final preds = graph.predecessors(v);
    if (preds != null) {
      return preds.find((u) => graph.node(u)?.dummy != null);
    }
  }
  return null;
}

void _addConflict(Map<String, Map<String, bool>> conflicts, String v, String w) {
  int t = v.compareTo(w);
  if (t > 0) {
    var tmp = v;
    v = w;
    w = tmp;
  }
  var conflictsV = conflicts[v];
  if (conflictsV == null) {
    conflicts[v] = conflictsV = {};
  }
  conflictsV[w] = true;
}

bool _hasConflict(Map<String, Map<String, bool>> conflicts, String v, String w) {
  int t = v.compareTo(w);
  if (t > 0) {
    var tmp = v;
    v = w;
    w = tmp;
  }
  final cv = conflicts[v];
  return cv != null && cv.containsKey(w);
}

AlignmentResult _verticalAlignment(
  Graph graph,
  List<List<String>> layering,
  Conflicts conflicts,
  List<String>? Function(String) neighborFn, [
  List<String>? corePath,
]) {
  Map<String, String> root = {}, align = {};
  PositionMap pos = {};

  for (var layer in layering) {
    layer.each((v, order) {
      root[v] = v;
      align[v] = v;
      pos[v] = order.toDouble();
    });
  }

  for (var layer in layering) {
    double prevIdx = -1;
    double alreadyAlignedIndex = -1;
    var hasShifted = false;
    var modifiedLayer = layer;
    final coreNodeIndex = layer.indexWhere(
      (node) => corePath?.contains(node) == true || _isInCorePath(node, graph, corePath),
    );
    if (coreNodeIndex > 0) {
      modifiedLayer = [layer[coreNodeIndex], ...layer.sublist(0, coreNodeIndex), ...layer.sublist(coreNodeIndex + 1)];
      hasShifted = true;
    }
    for (var v in modifiedLayer) {
      var wsRaw = List<String>.from(neighborFn(v) ?? <String>[]);
      if (wsRaw.isNotEmpty) {
        if (corePath?.contains(v) == true) {
          wsRaw = wsRaw.where((neighbor) => _isInCorePath(neighbor, graph, corePath)).toList();
        }
        final ws = wsRaw
          ..sort((a, b) {
            final posA = pos[a] ?? 0;
            final posB = pos[b] ?? 0;
            return posA.compareTo(posB);
          });
        final mp = (ws.length - 1) / 2;

        for (int i = mp.floor(), il = mp.ceil(); i <= il; ++i) {
          if (i >= ws.length) {
            continue;
          }
          final w = ws[i];
          final posW = pos[w];
          if (posW != null &&
              align[v] == v &&
              prevIdx < posW &&
              posW != alreadyAlignedIndex &&
              !_hasConflict(conflicts, v, w)) {
            final rootW = root[w];
            if (rootW != null) {
              align[w] = v;
              align[v] = root[v] = rootW;
              prevIdx = posW;
              if (hasShifted) {
                prevIdx = -1;
                alreadyAlignedIndex = posW;
                hasShifted = false;
              }
            }
          }
        }
      }
    }
  }

  return (root: root, align: align);
}

PositionMap _horizontalCompaction(
  LayoutGraph graph,
  List<List<String>> layering,
  Map<String, String> root,
  Map<String, String> align, [
  bool reverseSep = false,
]) {
  final PositionMap xs = {};
  final blockG = _buildBlockGraph(graph, layering, root, reverseSep);
  final BorderType borderType = reverseSep ? BorderType.borderLeft : BorderType.borderRight;

  void iterate(void Function(String) setXsFunc, List<String> Function(String) nextNodesFunc) {
    final List<String> stack = List<String>.from(blockG.nodes().slice(0));
    final Map<String, bool> visited = {};

    String? elem = stack.removeLastOrNull();
    while (elem != null) {
      if ((visited[elem] == true)) {
        setXsFunc.call(elem);
      } else {
        visited[elem] = true;
        stack.add(elem);
        for (var nextElem in nextNodesFunc(elem)) {
          stack.add(nextElem);
        }
      }
      elem = stack.removeLastOrNull();
    }
  }

  // First pass, assign smallest coordinates
  void pass1(String elem) {
    final inEdges = blockG.inEdges(elem);
    if (inEdges != null) {
      xs[elem] = inEdges.reduce2<num>((e, acc) {
        final xsV = xs[e.v] ?? 0;
        final edgeWeight = blockG.edge(e) ?? 0.0;

        return math.max(acc, (xsV + edgeWeight));
      }, 0).toDouble();
    } else {
      xs[elem] = 0;
    }
  }

  // Second pass, assign greatest coordinates
  void pass2(String elem) {
    final outEdges = blockG.outEdges(elem);
    var minv = double.infinity;
    if (outEdges != null) {
      minv = outEdges.reduce2((e, acc) {
        final xsW = xs[e.w] ?? 0;
        final edgeWeight = blockG.edge(e) ?? 0;
        return math.min(acc, xsW - edgeWeight);
      }, double.infinity);
    }

    final node = graph.node(elem);
    if (minv != double.infinity && borderType != node?.borderType) {
      xs[elem] = math.max(xs[elem] as num, minv).toDouble();
    }
  }

  List<String> predecessorsWrapper(String elem) {
    return blockG.predecessors(elem) ?? [];
  }

  List<String> successorsWrapper(String elem) {
    return blockG.successors(elem) ?? [];
  }

  iterate(pass1, predecessorsWrapper);
  iterate(pass2, successorsWrapper);

  for (var v in align.keys) {
    final rootV = root[v];
    if (rootV != null) {
      xs[v] = xs[rootV] ?? 0;
    }
  }
  return xs;
}

Graph<NodeAttr, EdgeAttr, num> _buildBlockGraph(
  LayoutGraph graph,
  List<List<String>> layering,
  Map<String, String> root,
  bool reverseSep,
) {
  final blockGraph = Graph<NodeAttr, EdgeAttr, num>();
  final graphLabel = graph.attr()!;
  final sepFn = _sep(graphLabel.nodeSep!, graphLabel.edgeSep!, reverseSep);

  for (var layer in layering) {
    String? u;
    for (var v in layer) {
      final vRoot = root[v];
      if (vRoot != null) {
        blockGraph.setNode(vRoot);
        if (u != null) {
          final uRoot = root[u];
          if (uRoot != null) {
            final prevMax = blockGraph.edge(uRoot, vRoot) ?? 0;
            blockGraph.setEdge(uRoot, vRoot, math.max(sepFn(graph, v, u), prevMax));
          }
        }
        u = v;
      }
    }
  }
  return blockGraph;
}

Map<String, double> _findSmallestWidthAlignment(LayoutGraph g, XssMap xss) {
  List<dynamic> initValue = [double.infinity, null];
  for (var item in xss.values) {
    double max = double.negativeInfinity;
    double min = double.infinity;
    for (var child in item.entries) {
      var halfWidth = _width(g, child.key) / 2;
      max = math.max(child.value + halfWidth, max);
      min = math.min(child.value - halfWidth, min);
    }
    var newMin = max - min;
    if (newMin < initValue[0]) {
      initValue = [newMin, item];
    }
  }
  return (initValue[1] as Map<String, double>?) ?? {};
}

void _alignCoordinates(XssMap xss, PositionMap alignTo) {
  final alignToVals = List<double>.from(alignTo.values);

  final alignToMin = alignToVals.min;
  final alignToMax = alignToVals.max;

  final alignList = [GraphAlign.utl, GraphAlign.utr, GraphAlign.dtl, GraphAlign.dtr];
  for (var alignment in alignList) {
    final xs = xss[alignment];
    double delta;
    if (xs == null || xs == alignTo) {
      continue;
    }

    final xsVals = List<double>.from(xs.values);
    delta = alignToMin - min(xsVals)!;
    if (!alignment.isL()) {
      delta = alignToMax - max(xsVals)!;
    }
    if (delta != 0) {
      Map<String, double> rm = {};
      xs.forEach((key, value) {
        rm[key] = value + delta;
      });
      xss[alignment] = rm;
    }
  }
}

PositionMap _balance(Map<GraphAlign, Map<String, double>> xss, GraphAlign? align) {
  final ulMap = xss[GraphAlign.utl];
  if (ulMap == null) {
    return {};
  }

  Map<String, double> map = {};
  for (var key in ulMap.keys) {
    if (align != null) {
      final alignment = xss[align];
      if (alignment != null && alignment[key] != null) {
        map[key] = alignment[key]!;
        continue;
      }
    }
    List<double> xs = [];
    for (var ve in xss.values) {
      xs.add(ve[key] ?? 0);
    }
    xs.sort();
    double v1 = xs.length >= 2 ? xs[1] : 0;
    double v2 = xs.length >= 3 ? xs[2] : 0;
    map[key] = (v1 + v2) / 2;
  }
  return map;
}

Map<String, double> positionX(LayoutGraph g, [List<String>? corePath]) {
  final List<List<String>> layering = util.buildLayerMatrix(g);
  final Map<String, Map<String, bool>> conflicts = _mergeMap(
    _findType1Conflicts(g, layering),
    _findType2Conflicts(g, layering),
  );
  XssMap xss = {};
  List<List<String>> adjustedLayering;
  for (var vert in ["u", "d"]) {
    adjustedLayering = vert == "u" ? layering : layering.reversed.map((layer) => List<String>.from(layer)).toList();
    for (var horiz in ["l", "r"]) {
      if (horiz == "r") {
        adjustedLayering = List.from(
          adjustedLayering.map((inner) {
            return inner.reverse2();
          }),
        );
      }
      List<String>? Function(String) neighborFn = (vert == "u" ? g.predecessors : g.successors);

      final align = _verticalAlignment(g, adjustedLayering, conflicts, neighborFn, corePath);
      Map<String, double> xs = _horizontalCompaction(g, adjustedLayering, align.root, align.align, horiz == "r");
      if (horiz == "r") {
        Map<String, double> rm = {};
        xs.forEach((key, value) {
          rm[key] = -value;
        });
        xs = rm;
      }
      xss[GraphAlign.fromStr('${vert}t$horiz')] = xs;
    }
  }
  var smallestWidth = _findSmallestWidthAlignment(g, xss);
  _alignCoordinates(xss, smallestWidth);
  return _balance(xss, g.attr()!.align);
}

num Function(LayoutGraph, String, String) _sep(num nodeSep, num edgeSep, bool reverseSep) {
  return (LayoutGraph g, String v, String w) {
    final vLabel = g.node(v)!;
    final wLabel = g.node(w)!;
    num sum = 0;
    num? delta;
    sum += vLabel.width / 2;

    final labelPos = vLabel.labelPos;
    if (labelPos == LabelPosition.left) {
      delta = -vLabel.width / 2;
    } else if (labelPos == LabelPosition.right) {
      delta = vLabel.width / 2;
    }

    if (delta != null) {
      sum += reverseSep ? delta : -delta;
    }

    delta = null;
    sum += (vLabel.dummy != null ? edgeSep : nodeSep) / 2;
    sum += (wLabel.dummy != null ? edgeSep : nodeSep) / 2;
    sum += wLabel.width / 2;

    final lab = wLabel.labelPos;
    if (lab == LabelPosition.left) {
      delta = wLabel.width / 2;
    } else if (lab == LabelPosition.right) {
      delta = -wLabel.width / 2;
    }
    if (delta != null) {
      sum += reverseSep ? delta : -delta;
    }
    return sum;
  };
}

num _width(LayoutGraph g, String v) => g.node(v)!.width;

bool _isInCorePath(String v, Graph graph, List<String>? corePath) {
  if (corePath == null || corePath.isEmpty) {
    return false;
  }
  final node = graph.node(v);
  if (node is! NodeAttr || node.edge == null) {
    return false;
  }
  if (node.edgeLabel?.reversed == true) {
    return false;
  }
  final sourceIndex = corePath.indexOf(node.edge!.v);
  final targetIndex = corePath.indexOf(node.edge!.w);
  if (sourceIndex < 0 || targetIndex < 0) {
    return false;
  }
  return sourceIndex == (targetIndex + 1) % corePath.length || sourceIndex == (targetIndex - 1) % corePath.length;
}

Map<String, Map<String, bool>> _mergeMap(Map<String, Map<String, bool>> m1, Map<String, Map<String, bool>> m2) {
  Map<String, Map<String, bool>> map = {};
  map.addAll(m1);
  m2.forEach((key, value) {
    Map<String, bool> cm = map[key] ?? {};
    map[key] = cm;
    cm.addAll(value);
  });
  return map;
}
