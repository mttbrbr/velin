import 'dart:async';

/// A bounded queue for durable edits. Rendering uses a separate latest-only queue.
final class SerialQueue {
  SerialQueue({this.capacity = 8});
  final int capacity;
  Future<void> _tail = Future.value();
  int _pending = 0;

  Future<T> run<T>(Future<T> Function() action) {
    if (_pending >= capacity) return Future.error(StateError('Queue is full.'));
    _pending++;
    final result = _tail.then((_) => action()).whenComplete(() => _pending--);
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}
