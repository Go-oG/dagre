abstract class ListNode {
  ListNode? _next;
  ListNode? _prev;

  void unlink() {
    _prev!._next = _next;
    _next!._prev = _prev;
    _next = null;
    _prev = null;
  }
}

class LinkedList {
  late final _SentinelNode _sentinel;

  LinkedList() {
    _sentinel = _SentinelNode();
    _sentinel._next = _sentinel;
    _sentinel._prev = _sentinel;
  }

  ListNode? dequeue() {
    final entry = _sentinel._prev;
    if (!identical(entry, _sentinel)) {
      entry?.unlink();
      return entry;
    }
    return null;
  }

  void enqueue(ListNode entry) {
    if (entry._prev != null && entry._next != null) {
      entry.unlink();
    }

    entry._next = _sentinel._next;
    _sentinel._next!._prev = entry;
    _sentinel._next = entry;
    entry._prev = _sentinel;
  }
}

class _SentinelNode extends ListNode {}
