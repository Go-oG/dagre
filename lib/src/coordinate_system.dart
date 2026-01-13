import 'package:dart_dagre/src/graph/graph.dart';
import 'package:dart_dagre/src/model/common.dart';
import 'package:dart_dagre/src/util/list_util.dart';

List<double> toParentCoords(
  double x,
  double y,
  double clusterX,
  double clusterY,
  double subgraphCenterX,
  double subgraphCenterY,
) {
  return [clusterX + (x - subgraphCenterX), clusterY + (y - subgraphCenterY)];
}

List<double> toSubgraphCoords(
  double x,
  double y,
  double clusterX,
  double clusterY,
  double subgraphCenterX,
  double subgraphCenterY,
) {
  return [subgraphCenterX + (x - clusterX), subgraphCenterY + (y - clusterY)];
}

void adjust(Graph g) {
  var rankDir = (g.attr() as GraphAttr).rankDir;
  if (rankDir == RankDir.ltr || rankDir == RankDir.rtl) {
    _swapWidthHeight(g);
  }
}

void undo(Graph g) {
  var rankDir = (g.attr() as GraphAttr).rankDir;
  if (rankDir == RankDir.btt || rankDir == RankDir.rtl) {
    _reverseY(g);
  }

  if (rankDir == RankDir.ltr || rankDir == RankDir.rtl) {
    _swapXY(g);
    _swapWidthHeight(g);
  }
}

void _swapWidthHeight(Graph g) {
  for (var v in g.nodes()) {
    _swapWidthHeightOne(g.node(v));
  }
  for (var e in g.edges()) {
    _swapWidthHeightOne(g.edge(e));
  }
}

void _swapWidthHeightOne(Object attrs) {
  if (attrs is NodeAttr || attrs is EdgeAttr) {
    final da = attrs as dynamic;
    var w = da.width;
    da.width = da.height;
    da.height = w;
  }
}

void _reverseY(Graph g) {
  for (var v in g.nodes()) {
    final np = g.node(v) as NodeAttr;
    np.y = -np.y!;
  }
  for (var e in g.edges()) {
    final edgeLabel = g.edge(e) as EdgeAttr;
    edgeLabel.points?.each((p, i) {
      p.y = -p.y;
    });
    if (edgeLabel.y != null) {
      edgeLabel.y = -edgeLabel.y!;
    }
  }
}

void _swapXY(Graph g) {
  for (var v in g.nodes()) {
    _swapXYOne(g.node(v));
  }

  for (var e in g.edges()) {
    final edgeLabel = g.edge(e) as EdgeAttr;

    edgeLabel.points?.each((p, i) {
      _swapXYOne(p);
    });
    if (edgeLabel.x != null) {
      _swapXYOne(edgeLabel);
    }
  }
}

void _swapXYOne(Object attrs) {
  if (attrs is NodeAttr || attrs is EdgeAttr || attrs is Point) {
    final da = attrs as dynamic;
    final v = da.x;
    da.x = da.y;
    da.y = v;
  }
}
