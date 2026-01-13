import '../../model/common.dart';
import '../graph.dart';
import 'dfs.dart';

List<String> preorder(Graph g, List<String> vs) {
  return dfs(g, vs, DFSOrder.pre);
}
