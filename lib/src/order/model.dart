class OrderEntry {
  List<String> vs;
  int i;
  double? barycenter;
  double? weight;

  OrderEntry({required this.vs, required this.i, this.barycenter, this.weight});
}

class BarycenterEntry {
  String v;
  double? baryCenter;
  double? weight;

  BarycenterEntry({required this.v, this.baryCenter, this.weight});
}

class OrderResult {
  List<String> vs;
  double? barycenter;
  double? weight;

  OrderResult({required this.vs, this.barycenter, this.weight});
}

class SortSubgraphResult extends OrderResult {
  final bool usedBias;

  SortSubgraphResult({
    required super.vs,
    super.barycenter,
    super.weight,
    required this.usedBias,
  });

  OrderResult get result => this;
}
