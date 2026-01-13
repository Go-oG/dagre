library dagre;

import 'dart:ui';

import 'package:dart_dagre/src/model/common.dart';

import 'src/layout.dart' as layer;

export 'src/graph/graph.dart' show Edge, Graph;
export 'src/model/common.dart'
    show
        Acyclicer,
        CustomOrder,
        EdgeAttr,
        GraphAlign,
        GraphAttr,
        LabelPosition,
        LayoutConfig,
        LayoutGraph,
        LayoutOptions,
        NodeCollection,
        NodeAttr,
        OrderConstraint,
        Point,
        RankDir,
        RankAlign,
        Ranker,
        RankerFunction,
        WeightFunction;
export 'src/order/index.dart' show OrderOptions;

/// 对 [graph] 执行布局并将结果原地写回
///
/// 图配置由 [GraphAttr] 提供，运行期布局选项由 [options] 提供
/// 多次传入同一个 [LayoutGraph] 时会复用动态布局状态
LayoutGraph dagreLayout(LayoutGraph graph, [LayoutOptions options = const LayoutOptions()]) {
  final graphAttr = graph.attr();
  if (graphAttr == null) {
    throw StateError('图必须设置 GraphAttr');
  }
  for (final nodeId in graph.nodes()) {
    if (graph.node(nodeId) == null) {
      throw StateError('节点 $nodeId 必须设置 NodeAttr');
    }
  }
  for (final edge in graph.edges()) {
    if (graph.edge(edge) == null) {
      throw StateError('边 ${edge.v} -> ${edge.w} 必须设置 EdgeAttr');
    }
  }
  if (graph.nodeCount() == 0) {
    graphAttr.width = 0;
    graphAttr.height = 0;
    return graph;
  }
  return layer.DagreLayout.layout(graph, config: options);
}

extension NodeLabelExt on NodeAttr {
  /// 获取节点布局边界
  Rect? get rect {
    final centerX = x;
    final centerY = y;
    if (centerX == null || centerY == null) {
      return null;
    }
    return Rect.fromCenter(center: Offset(centerX, centerY), width: width, height: height);
  }
}

extension EdgeLabelExt on EdgeAttr {
  /// 将边路径转换为 Flutter 坐标
  List<Offset> get offsetPoints => [for (final point in points ?? const <Point>[]) Offset(point.x, point.y)];
}
