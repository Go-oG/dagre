class _Unique {
  static final _Unique instance = _Unique._();

  _Unique._();

  final Set<int> _usedSet = {};
  int _now = 0;

  String uniqueId() {
    int t = _now + 1;
    while (_usedSet.contains(t)) {
      t += 1;
    }
    _now = t;
    _usedSet.add(t);
    return '$t';
  }
}

String uniqueId([String prefix = '']) {
  return "$prefix${_Unique.instance.uniqueId()}";
}

List<int> range(int start, int end, [int step = 1]) {
  if (step == 0) {
    throw ArgumentError.value(step, 'step', 'must not be zero');
  }
  if ((step > 0 && start >= end) || (step < 0 && start <= end)) {
    return <int>[];
  }

  final distance = step > 0 ? end - start : start - end;
  final stepSize = step.abs();
  final length = (distance + stepSize - 1) ~/ stepSize;
  return List<int>.generate(length, (index) => start + index * step);
}
