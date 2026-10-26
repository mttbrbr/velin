import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:velin/application/serial_queue.dart';

void main() {
  test(
    'bounded edits stay ordered and errors do not poison subsequent edits',
    () async {
      final queue = SerialQueue(capacity: 2);
      final gate = Completer<void>();
      final events = <int>[];
      final first = queue.run(() async {
        await gate.future;
        events.add(1);
      });
      final second = queue.run(() async {
        events.add(2);
      });
      await expectLater(queue.run(() async {}), throwsStateError);
      gate.complete();
      await Future.wait([first, second]);
      expect(events, [1, 2]);
      await expectLater(
        queue.run(() async => throw StateError('write failed')),
        throwsStateError,
      );
      expect(await queue.run(() async => 42), 42);
    },
  );
  test('capacity is released before the returned future completes', () async {
    final queue = SerialQueue(capacity: 1);
    await queue.run(() async {});
    await queue.run(() async {});
  });
}
