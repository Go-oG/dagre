import 'package:dart_dagre/src/order/index.dart';

import '../graph/graph.dart';

class LayoutGraph extends Graph<GraphAttr, NodeAttr, EdgeAttr> {
  LayoutGraph({super.directed, super.multigraph, super.compound});

  @override
  LayoutGraph createGraph({required bool directed, required bool multigraph, required bool compound}) {
    return LayoutGraph(directed: directed, multigraph: multigraph, compound: compound);
  }
}

enum DFSOrder { post, pre }

class Point {
  double x;
  double y;

  Point(this.x, this.y);

  @override
  String toString() {
    return "[x: ${x.toStringAsFixed(2)}, y: ${y.toStringAsFixed(2)}]";
  }
}

enum Acyclicer { greedy }

enum Ranker { networkSimplex, tightTree, longestPath, none }

enum RankAlign { top, center, bottom }

enum Relationship { inEdges, outEdges }

enum Dummy { edge, border, edgeLabel, edgeProxy, selfEdge, root }

enum BorderType { borderLeft, borderRight }

enum RankDir {
  ttb,
  btt,
  ltr,
  rtl;

  static const tb = ttb;
  static const bt = btt;
  static const lr = ltr;
  static const rl = rtl;
}

enum LabelPosition { left, center, right }

enum GraphAlign {
  //up to Left
  utl,
  // up to Right
  utr,
  // down to Left
  dtl,
  // down to Right
  dtr;

  static const ul = utl;
  static const ur = utr;
  static const dl = dtl;
  static const dr = dtr;

  bool isL() {
    return this == utl || this == dtl;
  }

  static GraphAlign fromStr(String str) {
    str = str.toLowerCase();
    if (str == "utl") {
      return utl;
    }
    if (str == "utr") {
      return utr;
    }
    if (str == "dtl") {
      return dtl;
    }
    if (str == "dtr") {
      return dtr;
    }
    throw Error();
  }
}

// Node label with all possible properties used during layout
class NodeAttr {
  double width = 0;
  double height = 0;
  double? x;
  double? y;

  num? rank;
  int? order;
  Edge? e;
  Dummy? dummy;
  BorderType? borderType;

  String? borderTop;
  String? borderBottom;
  List<String>? borderLeft;
  List<String>? borderRight;

  int? minRank;
  int? maxRank;
  String? label;
  LabelPosition? labelPos;

  String? className;

  double? padding;
  double? paddingX;
  double? paddingY;

  double? rx;
  double? ry;
  String? shape;
  RankDir? rankDir;
  double? rankSep;
  double? nodeSep;
  GraphAlign? align;
  EdgeAttr? edgeLabel;
  Edge? edge;
  List<SelfEdgeData>? selfEdges;
  LayoutGraph? clusterSubgraph;
  Map<String, Object> extra = {};

  NodeAttr({
    this.width = 0,
    this.height = 0,
    this.x,
    this.y,
    this.rank,
    this.order,
    this.e,
    this.dummy,
    this.borderType,
    this.borderTop,
    this.borderBottom,
    this.borderLeft,
    this.borderRight,
    this.minRank,
    this.maxRank,
    this.label,
    this.labelPos,
    this.className,
    this.padding,
    this.paddingX,
    this.paddingY,
    this.rx,
    this.ry,
    this.shape,
    this.rankDir,
    this.rankSep,
    this.nodeSep,
    this.align,
    this.edgeLabel,
    this.edge,
    this.selfEdges,
    this.clusterSubgraph,
  });

  NodeAttr copy() {
    return NodeAttr(
      width: width,
      height: height,
      x: x,
      y: y,
      rank: rank,
      order: order,
      e: e,
      dummy: dummy,
      borderType: borderType,
      borderTop: borderTop,
      borderBottom: borderBottom,
      borderLeft: borderLeft == null ? null : List<String>.from(borderLeft!),
      borderRight: borderRight == null ? null : List<String>.from(borderRight!),
      minRank: minRank,
      maxRank: maxRank,
      label: label,
      labelPos: labelPos,
      className: className,
      padding: padding,
      paddingX: paddingX,
      paddingY: paddingY,
      rx: rx,
      ry: ry,
      shape: shape,
      rankDir: rankDir,
      rankSep: rankSep,
      nodeSep: nodeSep,
      align: align,
      edgeLabel: edgeLabel,
      edge: edge,
      selfEdges: selfEdges == null ? null : List<SelfEdgeData>.from(selfEdges!),
      clusterSubgraph: clusterSubgraph,
    )..extra = Map<String, Object>.from(extra);
  }
}

class SelfEdgeData {
  Edge e;
  EdgeAttr data;

  SelfEdgeData(this.e, this.data);
}

// Edge label with all possible properties used during layout
class EdgeAttr {
  List<Point>? points;
  double? width;
  double? height;
  double? minLen;
  double? weight;
  LabelPosition? labelPos;

  double? labelOffset;
  int? labelRank;
  double? x;
  double? y;
  double? e;
  bool? reversed;
  String? forwardName;
  bool? selfEdge;
  bool? nestingEdge;
  double? cutValue;
  num? lim;
  num? low;
  String? parent;
  EdgeAttr? edgeLabel;
  Edge? edgeObj;
  Map<String, Object> extra = {};

  EdgeAttr({
    this.points,
    this.width,
    this.height,
    this.minLen,
    this.weight,
    this.labelPos,
    this.labelOffset,
    this.labelRank,
    this.x,
    this.y,
    this.e,
    this.reversed,
    this.forwardName,
    this.selfEdge,
    this.nestingEdge,
    this.cutValue,
    this.lim,
    this.low,
    this.parent,
    this.edgeLabel,
    this.edgeObj,
  });

  EdgeAttr copy() {
    return EdgeAttr(
      points: points?.map((point) => Point(point.x, point.y)).toList(),
      width: width,
      height: height,
      minLen: minLen,
      weight: weight,
      labelPos: labelPos,
      labelOffset: labelOffset,
      labelRank: labelRank,
      x: x,
      y: y,
      e: e,
      reversed: reversed,
      forwardName: forwardName,
      selfEdge: selfEdge,
      nestingEdge: nestingEdge,
      cutValue: cutValue,
      lim: lim,
      low: low,
      parent: parent,
      edgeLabel: edgeLabel,
      edgeObj: edgeObj,
    )..extra = Map<String, Object>.from(extra);
  }
}

// Graph label with layout configuration
class GraphAttr {
  double? width;
  double? height;
  num? maxRank;
  bool? compound;
  RankDir? rankDir;
  GraphAlign? align;
  double? nodeSep;
  double? edgeSep;
  double? rankSep;
  double? marginX;
  double? marginY;
  Acyclicer? acyclicer;
  Ranker? ranker;
  RankerFunction? rankerFunction;
  RankAlign? rankAlign;
  String? nestingRoot;
  double? nodeRankFactor;
  List<String>? dummyChains;

  GraphAttr({
    this.width,
    this.height,
    this.maxRank,
    this.compound,
    this.rankDir,
    this.align,
    this.nodeSep,
    this.edgeSep,
    this.rankSep,
    this.marginX,
    this.marginY,
    this.acyclicer,
    this.ranker,
    this.rankerFunction,
    this.rankAlign,
    this.nestingRoot,
    this.nodeRankFactor,
    this.dummyChains,
  });

  GraphAttr copy() {
    return GraphAttr(
      width: width,
      height: height,
      maxRank: maxRank,
      compound: compound,
      rankDir: rankDir,
      align: align,
      nodeSep: nodeSep,
      edgeSep: edgeSep,
      rankSep: rankSep,
      marginX: marginX,
      marginY: marginY,
      acyclicer: acyclicer,
      ranker: ranker,
      rankerFunction: rankerFunction,
      rankAlign: rankAlign,
      nestingRoot: nestingRoot,
      nodeRankFactor: nodeRankFactor,
      dummyChains: dummyChains == null ? null : List<String>.from(dummyChains!),
    );
  }
}

class Constraint extends OrderConstraint {
  Constraint(super.left, super.right);
}

typedef CustomOrder =
    void Function(
      LayoutGraph graph,
      void Function(LayoutGraph graph, [OrderOptions opts, NodeCollection oldNodes]) order,
    );

class LayoutConfig {
  final CustomOrder? customOrder;
  final bool? disableOptimalOrderHeuristic;
  final List<OrderConstraint>? constraints;
  final bool? useDynamic;
  final List<String>? corePath;

  const LayoutConfig({
    this.customOrder,
    this.disableOptimalOrderHeuristic,
    this.constraints,
    this.useDynamic,
    this.corePath,
  });
}

class OrderConstraint {
  String left;
  String right;
  OrderConstraint(this.left, this.right);
}

class LayoutOptions {
  final CustomOrder? customOrder;
  final bool disableOptimalOrderHeuristic;
  final List<OrderConstraint>? constraints;
  final bool useDynamic;
  final List<String>? corePath;

  const LayoutOptions({
    this.customOrder,
    this.disableOptimalOrderHeuristic = false,
    this.constraints,
    this.useDynamic = true,
    this.corePath,
  });
}

// Function types
typedef RankerFunction = void Function(LayoutGraph graph);

typedef WeightFunction = double Function(Edge edge);

// Utility types
typedef WeightMap = Map<String, double>;

typedef NodeCollection = Map<String, NodeAttr>?;

class PartitionResult<T> {
  List<T> lhs = [];
  List<T> rhs = [];
}
