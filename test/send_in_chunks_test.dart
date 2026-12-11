import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  group('sendInChunks', () {
    test('slices 10 bytes by 4 into 4, 4, 2 in order', () async {
      final chunks = <List<int>>[];
      await sendInChunks(
        Uint8List.fromList(List.generate(10, (i) => i)),
        chunkSize: 4,
        write: (c) async => chunks.add(c.toList()),
      );
      expect(chunks, [
        [0, 1, 2, 3],
        [4, 5, 6, 7],
        [8, 9],
      ]);
    });

    test('writes never overlap', () async {
      final events = <String>[];
      var n = 0;
      await sendInChunks(
        Uint8List(10),
        chunkSize: 4,
        write: (c) async {
          final id = n++;
          events.add('start$id');
          await Future<void>.delayed(const Duration(milliseconds: 5));
          events.add('end$id');
        },
      );
      expect(events, [
        'start0', 'end0', 'start1', 'end1', 'start2', 'end2', //
      ]);
    });

    test('chunkSize < 1 throws ArgumentError', () {
      expect(
        () => sendInChunks(Uint8List(3), chunkSize: 0, write: (_) async {}),
        throwsArgumentError,
      );
    });

    test('empty data makes no writes', () async {
      var calls = 0;
      await sendInChunks(
        Uint8List(0),
        chunkSize: 4,
        write: (_) async => calls++,
      );
      expect(calls, 0);
    });

    test('pause is awaited between chunks but not after the last', () async {
      final sw = Stopwatch()..start();
      final stamps = <int>[];
      await sendInChunks(
        Uint8List(9),
        chunkSize: 3,
        pause: const Duration(milliseconds: 60),
        write: (_) async => stamps.add(sw.elapsedMilliseconds),
      );
      final total = sw.elapsedMilliseconds;
      expect(stamps.length, 3);
      expect(stamps[1] - stamps[0], greaterThanOrEqualTo(50));
      expect(stamps[2] - stamps[1], greaterThanOrEqualTo(50));
      // No trailing pause after the last chunk.
      expect(total - stamps[2], lessThan(40));
    });
  });
}
