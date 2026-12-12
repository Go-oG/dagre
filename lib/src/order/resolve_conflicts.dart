import 'dart:math' as math;

import 'package:dart_dagre/src/order/model.dart';
import 'package:dart_dagre/src/util/list_util.dart';

import '../graph/graph.dart';

List<OrderEntry> resolveConflicts(
  List<BarycenterEntry> entries,
  Graph constraintGraph,
) {
  Map<String, MappedEntry> mappedEntries = {};
  entries.each((entry, i) {
    final tmp = MappedEntry(
      indegree: 0,
      inList: [],
      out: [],
      vs: [entry.v],
      i: i,
    );

    if (entry.baryCenter != null) {
      tmp.barycenter = entry.baryCenter;
      tmp.weight = entry.weight;
    }
    mappedEntries[entry.v] = tmp;
  });

  for (var e in constraintGraph.edges()) {
    var entryV = mappedEntries[e.v];
    var entryW = mappedEntries[e.w];
    if (entryV != null && entryW != null) {
      entryW.indegree += 1;
      entryV.out.add(entryW);
    }
  }

  List<MappedEntry> sourceSet = List.from(
    mappedEntries.values.where((entry) {
      return entry.indegree == 0;
    }),
  );
  return _doResolveConflicts(sourceSet, mappedEntries.values);
}

typedef _ResolveFun = void Function(MappedEntry);

List<OrderEntry> _doResolveConflicts(
  List<MappedEntry> sourceSet,
  Iterable<MappedEntry> allEntries,
) {
  List<MappedEntry> entries = [];
  final processed = <MappedEntry>{};

  _ResolveFun handleIn(MappedEntry vEntry) {
    return (MappedEntry uEntry) {
      if (uEntry.merged == true) {
        return;
      }
      if (uEntry.barycenter == null ||
          vEntry.barycenter == null ||
          uEntry.barycenter! >= vEntry.barycenter!) {
        _mergeEntries(vEntry, uEntry);
      }
    };
  }

  _ResolveFun handleOut(MappedEntry vEntry) {
    return (MappedEntry wEntry) {
      wEntry.inList.add(vEntry);
      if (--wEntry.indegree == 0) {
        sourceSet.add(wEntry);
      }
    };
  }

  while (sourceSet.isNotEmpty) {
    var entry = sourceSet.removeLast();
    entries.add(entry);
    processed.add(entry);
    entry.inList.reverseSelf().forEach(handleIn(entry));
    entry.out.forEach(handleOut(entry));
  }

  // 约束图出现环时没有可处理的源节点，保留剩余节点避免布局层丢失
  for (final entry in allEntries) {
    if (!processed.contains(entry) && entry.merged != true) {
      entries.add(entry);
    }
  }

  return entries
      .filter((entry) {
        return entry.merged != true;
      })
      .map((entry) {
        return OrderEntry(
          vs: entry.vs,
          i: entry.i,
          barycenter: entry.barycenter,
          weight: entry.weight,
        );
      })
      .toList();
}

void _mergeEntries(MappedEntry target, MappedEntry source) {
  num sum = 0;
  num weight = 0;

  if ((target.weight ?? 0) != 0) {
    sum += target.barycenter! * target.weight!;
    weight += target.weight!;
  }

  if ((source.weight ?? 0) != 0) {
    sum += source.barycenter! * source.weight!;
    weight += source.weight!;
  }

  target.vs = source.vs.concat(target.vs);
  target.barycenter = weight == 0 ? null : sum / weight;
  target.weight = weight.toDouble();
  target.i = math.min(source.i, target.i);
  source.merged = true;
}

class MappedEntry {
  int indegree;
  List<MappedEntry> inList;
  List<MappedEntry> out;
  List<String> vs;
  int i;
  double? barycenter;
  double? weight;
  bool? merged;
  Map<String, Object?> extras;

  MappedEntry({
    required this.indegree,
    required this.inList,
    required this.out,
    required this.vs,
    required this.i,
    this.barycenter,
    this.weight,
    this.merged,
    Map<String, Object?>? extras,
  }) : extras = extras ?? {};
}
