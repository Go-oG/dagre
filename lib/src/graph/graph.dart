const String _defaultEdgeName = '\x00';
const String _graphNode = '\x00';
const String _edgeKeyDelim = '\x01';

typedef NodeLabelFactory<T> = T? Function(String v);
typedef EdgeLabelFactory<T> = T? Function(String v, String w, [String? name]);

class Edge {
  final String v;
  final String w;
  final String? name;

  const Edge({required this.v, required this.w, this.name});
}

class Graph<GL, NL, EL> {
  final bool directed;
  final bool multigraph;
  final bool compound;

  GL? _attr;

  final Map<String, NL?> _nodes = <String, NL?>{};
  final Map<String, Map<String, Edge>> _in = <String, Map<String, Edge>>{};
  final Map<String, Map<String, int>> _preds = <String, Map<String, int>>{};
  final Map<String, Map<String, Edge>> _out = <String, Map<String, Edge>>{};
  final Map<String, Map<String, int>> _sucs = <String, Map<String, int>>{};
  final Map<String, Edge> _edgeObjs = <String, Edge>{};
  final Map<String, EL?> _edgeLabels = <String, EL?>{};

  int _nodeCount = 0;
  int _edgeCount = 0;

  Map<String, String>? _parent;
  Map<String, Map<String, bool>>? _children;

  NodeLabelFactory<NL> _defaultNodeLabelFn = _defaultNodeLabel;
  EdgeLabelFactory<EL> _defaultEdgeLabelFn = _defaultEdgeLabel;

  Graph({
    this.directed = true,
    this.multigraph = false,
    this.compound = false,
  }) {
    if (compound) {
      _parent = <String, String>{};
      _children = <String, Map<String, bool>>{};
      _children![_graphNode] = <String, bool>{};
    }
  }

  static T? _defaultNodeLabel<T>(String _) => null;

  static T? _defaultEdgeLabel<T>(String _, String __, [String? ___]) => null;

  bool get isDirected => directed;

  bool get isMultigraph => multigraph;

  bool get isCompound => compound;

  Graph<GL, NL, EL> createGraph({
    required bool directed,
    required bool multigraph,
    required bool compound,
  }) {
    return Graph<GL, NL, EL>(
      directed: directed,
      multigraph: multigraph,
      compound: compound,
    );
  }

  Graph<GL, NL, EL> setGraph(GL? label) {
    _attr = label;
    return this;
  }

  GL? attr() => _attr;

  Graph<GL, NL, EL> setDefaultNodeLabel(Object labelOrFn) {
    if (labelOrFn is Function) {
      _defaultNodeLabelFn = labelOrFn as NodeLabelFactory<NL>;
    } else {
      _defaultNodeLabelFn = (_) => labelOrFn as NL;
    }
    return this;
  }

  int nodeCount() => _nodeCount;

  List<String> nodes() => _nodes.keys.toList();

  List<String> sources() {
    return nodes().where((v) => (_in[v] ?? const {}).isEmpty).toList();
  }

  List<String> sinks() {
    return nodes().where((v) => (_out[v] ?? const {}).isEmpty).toList();
  }

  Graph setNodes(List<String> names, [NL? attr]) {
    for (final v in names) {
      setNode(v, attr);
    }
    return this;
  }

  Graph<GL, NL, EL> setNode(String name, [NL? attr]) {
    if (_nodes.containsKey(name)) {
      if (attr != null) {
        _nodes[name] = attr;
      }
      return this;
    }

    _nodes[name] = attr ?? _defaultNodeLabelFn(name);

    if (compound) {
      _parent![name] = _graphNode;
      _children![name] = <String, bool>{};
      _children![_graphNode]![name] = true;
    }

    _in[name] = <String, Edge>{};
    _preds[name] = <String, int>{};
    _out[name] = <String, Edge>{};
    _sucs[name] = <String, int>{};
    _nodeCount += 1;
    return this;
  }

  NL? node(String name) => _nodes[name];

  bool hasNode(String name) => _nodes.containsKey(name);

  Graph<GL, NL, EL> removeNode(String name) {
    if (_nodes.containsKey(name)) {
      void removeEdgeById(String e) => removeEdge(_edgeObjs[e]!);

      _nodes.remove(name);

      if (isCompound) {
        _removeFromParentsChildList(name);
        _parent!.remove(name);
        for (final child in children(name)) {
          setParent(child);
        }
        _children!.remove(name);
      }

      final incidentEdgeIds = <String>{
        ...?_in[name]?.keys,
        ...?_out[name]?.keys,
      };
      for (final e in incidentEdgeIds) {
        if (_edgeObjs.containsKey(e)) {
          removeEdgeById(e);
        }
      }
      _in.remove(name);
      _preds.remove(name);
      _out.remove(name);
      _sucs.remove(name);

      _nodeCount -= 1;
    }

    return this;
  }

  Graph<GL, NL, EL> setParent(String v, [String? parent]) {
    if (!isCompound) {
      throw StateError('Cannot set parent in a non-compound graph');
    }

    if (parent == null) {
      parent = _graphNode;
    } else {
      String? ancestor = parent;
      while (ancestor != null) {
        if (ancestor == v) {
          throw StateError(
            'Setting $parent as parent of $v would create a cycle',
          );
        }
        ancestor = this.parent(ancestor);
      }
      setNode(parent);
    }
    setNode(v);
    _removeFromParentsChildList(v);
    _parent![v] = parent;
    _children![parent]![v] = true;
    return this;
  }

  String? parent(String? v) {
    if (isCompound) {
      final p = _parent![v];
      if (p != _graphNode) {
        return p;
      }
    }
    return null;
  }

  List<String> children([String v = _graphNode]) {
    if (isCompound) {
      final c = _children![v];
      if (c != null) {
        return c.keys.toList();
      }
      return <String>[];
    }

    if (v == _graphNode) {
      return nodes();
    }

    if (hasNode(v)) {
      return <String>[];
    }

    return <String>[];
  }

  List<String>? predecessors(String v) {
    final p = _preds[v];
    if (p != null) {
      return p.keys.toList();
    }
    return null;
  }

  List<String>? successors(String v) {
    final s = _sucs[v];
    if (s != null) {
      return s.keys.toList();
    }
    return null;
  }

  List<String>? neighbors(String v) {
    final preds = predecessors(v);
    if (preds == null) {
      return null;
    }

    final union = <String>{...preds};
    final succs = successors(v) ?? const <String>[];
    union.addAll(succs);
    return union.toList();
  }

  bool isLeaf(String v) {
    final n = isDirected ? successors(v) : neighbors(v);
    return (n ?? const <String>[]).isEmpty;
  }

  Graph<GL, NL, EL> filterNodes(bool Function(String v) filter) {
    final copy = createGraph(
      directed: directed,
      multigraph: multigraph,
      compound: compound,
    );
    final g = attr();
    if (g != null) {
      copy.setGraph(g);
    }
    _nodes.forEach((v, value) {
      if (filter(v)) {
        copy.setNode(v, value);
      }
    });

    for (final e in _edgeObjs.values) {
      if (copy.hasNode(e.v) && copy.hasNode(e.w)) {
        copy.setEdge(e, edge(e));
      }
    }

    final parents = <String, String?>{};

    String? findParent(String v) {
      final p = parent(v);
      if (p == null || copy.hasNode(p)) {
        parents[v] = p;
        return p;
      }
      if (parents.containsKey(p)) {
        return parents[p];
      }
      return findParent(p);
    }

    if (isCompound) {
      for (final v in copy.nodes()) {
        copy.setParent(v, findParent(v));
      }
    }

    return copy;
  }

  Graph<GL, NL, EL> setDefaultEdgeLabel(Object labelOrFn) {
    if (labelOrFn is Function) {
      _defaultEdgeLabelFn = labelOrFn as EdgeLabelFactory<EL>;
    } else {
      _defaultEdgeLabelFn = (_, __, [___]) => labelOrFn as EL;
    }
    return this;
  }

  int edgeCount() => _edgeCount;

  List<Edge> edges() => _edgeObjs.values.toList();

  Graph<GL, NL, EL> setPath(List<String> nodes, [EL? label]) {
    if (nodes.isEmpty) {
      throw StateError('Cannot create a path from an empty node list');
    }
    for (var i = 0; i < nodes.length - 1; i++) {
      final v = nodes[i];
      final w = nodes[i + 1];
      setEdge(v, w, label);
    }
    return this;
  }

  Graph<GL, NL, EL> setEdge(Object v, [Object? w, EL? label, String? name]) {
    late String vStr;
    late String wStr;
    String? nameStr;
    EL? edgeValue;
    var valueSpecified = false;

    if (v is Edge) {
      vStr = v.v;
      wStr = v.w;
      nameStr = v.name;
      if (w != null) {
        edgeValue = (w is EL) ? w as EL : null;
        valueSpecified = true;
      }
    } else {
      vStr = '$v';
      wStr = '$w';
      nameStr = name;
      if (label != null) {
        edgeValue = label;
        valueSpecified = true;
      }
    }

    final e = _edgeArgsToId(isDirected, vStr, wStr, nameStr);
    if (_edgeLabels.containsKey(e)) {
      if (valueSpecified) {
        _edgeLabels[e] = edgeValue;
      }
      return this;
    }

    if (nameStr != null && !isMultigraph) {
      throw StateError('Cannot set a named edge when isMultigraph = false');
    }

    setNode(vStr);
    setNode(wStr);

    _edgeLabels[e] = valueSpecified
        ? edgeValue
        : _defaultEdgeLabelFn(vStr, wStr, nameStr);

    final edgeObj = _edgeArgsToObj(isDirected, vStr, wStr, nameStr);
    vStr = edgeObj.v;
    wStr = edgeObj.w;

    _edgeObjs[e] = edgeObj;
    _incrementOrInitEntry(_preds[wStr]!, vStr);
    _incrementOrInitEntry(_sucs[vStr]!, wStr);
    _in[wStr]![e] = edgeObj;
    _out[vStr]![e] = edgeObj;
    _edgeCount += 1;
    return this;
  }

  EL? edge(dynamic v, [String? w, String? name]) {
    final e = v is Edge
        ? _edgeObjToId(isDirected, v)
        : _edgeArgsToId(isDirected, '$v', '$w', name);
    return _edgeLabels[e];
  }

  Object? edgeAsObj(dynamic v, [String? w, String? name]) {
    final edgeLabel = v is Edge ? edge(v) : edge(v, w, name);

    if (edgeLabel != null &&
        edgeLabel is! num &&
        edgeLabel is! String &&
        edgeLabel is! bool) {
      return edgeLabel;
    }

    return <String, dynamic>{'label': edgeLabel};
  }

  bool hasEdge(dynamic v, [String? w, String? name]) {
    final e = v is Edge
        ? _edgeObjToId(isDirected, v)
        : _edgeArgsToId(isDirected, '$v', '$w', name);
    return _edgeLabels.containsKey(e);
  }

  Graph removeEdge(dynamic v, [String? w, String? name]) {
    final e = v is Edge
        ? _edgeObjToId(isDirected, v)
        : _edgeArgsToId(isDirected, '$v', '$w', name);

    final edgeObj = _edgeObjs[e];
    if (edgeObj != null) {
      final vStr = edgeObj.v;
      final wStr = edgeObj.w;
      _edgeLabels.remove(e);
      _edgeObjs.remove(e);
      _decrementOrRemoveEntry(_preds[wStr]!, vStr);
      _decrementOrRemoveEntry(_sucs[vStr]!, wStr);
      _in[wStr]!.remove(e);
      _out[vStr]!.remove(e);
      _edgeCount -= 1;
    }

    return this;
  }

  List<Edge>? inEdges(String v, [String? w]) {
    if (isDirected) {
      return _filterEdges(_in[v], v, w);
    }
    return nodeEdges(v, w);
  }

  List<Edge>? outEdges(String v, [String? w]) {
    if (isDirected) {
      return _filterEdges(_out[v], v, w);
    }
    return nodeEdges(v, w);
  }

  List<Edge>? nodeEdges(String v, [String? w]) {
    if (_nodes.containsKey(v)) {
      final merged = <String, Edge>{}
        ..addAll(_in[v] ?? const <String, Edge>{})
        ..addAll(_out[v] ?? const <String, Edge>{});
      return _filterEdges(merged, v, w);
    }
    return null;
  }

  void _removeFromParentsChildList(String v) {
    final p = _parent?[v];
    if (p != null) {
      _children?[p]?.remove(v);
    }
  }

  List<Edge>? _filterEdges(
    Map<String, Edge>? setV,
    String localEdge, [
    String? remoteEdge,
  ]) {
    if (setV == null) {
      return null;
    }

    final edges = setV.values.toList();
    if (remoteEdge == null) {
      return edges;
    }

    return edges
        .where(
          (edge) =>
              (edge.v == localEdge && edge.w == remoteEdge) ||
              (edge.v == remoteEdge && edge.w == localEdge),
        )
        .toList();
  }
}

void _incrementOrInitEntry(Map<String, int> map, String k) {
  if (map.containsKey(k)) {
    map[k] = map[k]! + 1;
  } else {
    map[k] = 1;
  }
}

void _decrementOrRemoveEntry(Map<String, int> map, String k) {
  if (map.containsKey(k)) {
    final next = map[k]! - 1;
    if (next == 0) {
      map.remove(k);
    } else {
      map[k] = next;
    }
  }
}

String _edgeArgsToId(bool isDirected, String v_, String w_, [String? name]) {
  var v = v_;
  var w = w_;

  if (!isDirected && v.compareTo(w) > 0) {
    final tmp = v;
    v = w;
    w = tmp;
  }

  return '$v$_edgeKeyDelim$w$_edgeKeyDelim${name ?? _defaultEdgeName}';
}

Edge _edgeArgsToObj(bool isDirected, String v_, String w_, [String? name]) {
  var v = v_;
  var w = w_;

  if (!isDirected && v.compareTo(w) > 0) {
    final tmp = v;
    v = w;
    w = tmp;
  }

  return Edge(v: v, w: w, name: name);
}

String _edgeObjToId(bool isDirected, Edge edgeObj) {
  return _edgeArgsToId(isDirected, edgeObj.v, edgeObj.w, edgeObj.name);
}
