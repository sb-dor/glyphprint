import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint_adapters_example/glyphprint_adapters_example.dart';

BleCharacteristicInfo c(
  String service,
  String characteristic, {
  bool write = false,
  bool noResponse = false,
}) =>
    BleCharacteristicInfo(
      serviceUuid: service,
      characteristicUuid: characteristic,
      canWrite: write,
      canWriteWithoutResponse: noResponse,
    );

void main() {
  group('normalizeUuid', () {
    test('expands 16-bit and 32-bit forms', () {
      expect(normalizeUuid('FFE1'), '0000ffe1-0000-1000-8000-00805f9b34fb');
      expect(
        normalizeUuid('0000ffe1'),
        '0000ffe1-0000-1000-8000-00805f9b34fb',
      );
    });

    test('accepts 128-bit with or without dashes and braces', () {
      const dashed = '49535343-8841-43f4-a8d4-ecbe34729bb3';
      expect(normalizeUuid(dashed.toUpperCase()), dashed);
      expect(normalizeUuid(dashed.replaceAll('-', '')), dashed);
      expect(normalizeUuid('{$dashed}'), dashed);
    });

    test('rejects non-hex and odd lengths', () {
      expect(() => normalizeUuid('zzzz'), throwsFormatException);
      expect(() => normalizeUuid('fff'), throwsFormatException);
      expect(() => normalizeUuid(''), throwsFormatException);
    });
  });

  group('selectWriteCharacteristic', () {
    final isscService = '49535343-fe7d-4ae5-8fa9-9fafd205e455';
    final isscChar = '49535343-8841-43f4-a8d4-ecbe34729bb3';

    test('prefers a known printer pair over other writable ones', () {
      final other = c('1234', '5678', write: true);
      final known = c(isscService, isscChar, write: true);
      expect(selectWriteCharacteristic([other, known]), same(known));
    });

    test('matches ffe0/ffe1 given in 128-bit form', () {
      final known = c(
        '0000FFE0-0000-1000-8000-00805F9B34FB',
        'ffe1',
        noResponse: true,
      );
      expect(selectWriteCharacteristic([known]), same(known));
    });

    test('ignores a known pair that is not writable', () {
      final readOnly = c(isscService, isscChar);
      expect(
        selectWriteCharacteristic([readOnly], allowAnyWritable: false),
        isNull,
      );
    });

    test('falls back to any writable, but not in generic services', () {
      final gap = c('1800', '2a00', write: true);
      final vendor = c('aaaa', 'bbbb', noResponse: true);
      expect(selectWriteCharacteristic([gap, vendor]), same(vendor));
      expect(selectWriteCharacteristic([gap]), isNull);
    });

    test('fallback can be switched off', () {
      final vendor = c('aaaa', 'bbbb', write: true);
      expect(
        selectWriteCharacteristic([vendor], allowAnyWritable: false),
        isNull,
      );
    });

    test('explicit UUIDs win and never fall back', () {
      final known = c(isscService, isscChar, write: true);
      final mine = c('aaaa', 'bbbb', write: true);
      expect(
        selectWriteCharacteristic(
          [known, mine],
          serviceUuid: 'AAAA',
          characteristicUuid: 'bbbb',
        ),
        same(mine),
      );
      expect(
        selectWriteCharacteristic([known], serviceUuid: 'aaaa'),
        isNull,
      );
    });

    test('service only picks the first writable in that service', () {
      final a = c('aaaa', '0001');
      final b = c('aaaa', '0002', write: true);
      expect(selectWriteCharacteristic([a, b], serviceUuid: 'aaaa'), same(b));
    });

    test('empty list gives null', () {
      expect(selectWriteCharacteristic([]), isNull);
    });
  });

  group('chooseWriteMode', () {
    test('uses acknowledged writes when available', () {
      expect(
        chooseWriteMode(c('aaaa', 'bbbb', write: true, noResponse: true)),
        BleWriteMode.withResponse,
      );
    });

    test('uses unacknowledged writes only when nothing else is offered', () {
      expect(
        chooseWriteMode(c('aaaa', 'bbbb', noResponse: true)),
        BleWriteMode.withoutResponse,
      );
    });
  });

  group('bleChunkSizeForMtu', () {
    test('is mtu minus the 3 byte header', () {
      expect(bleChunkSizeForMtu(185), 182);
      expect(bleChunkSizeForMtu(23), 20);
    });

    test('never goes below 20 for small or bogus MTUs', () {
      expect(bleChunkSizeForMtu(0), 20);
      expect(bleChunkSizeForMtu(-5), 20);
      expect(bleChunkSizeForMtu(22), 20);
    });

    test('is capped at the ATT attribute limit of 512', () {
      expect(bleChunkSizeForMtu(515), 512);
      expect(bleChunkSizeForMtu(517), 512);
      expect(bleChunkSizeForMtu(10000), 512);
    });

    test('honours a lower maxChunk and validates it', () {
      expect(bleChunkSizeForMtu(512, maxChunk: 100), 100);
      expect(bleChunkSizeForMtu(50, maxChunk: 100), 47);
      expect(() => bleChunkSizeForMtu(185, maxChunk: 19), throwsArgumentError);
      expect(
        () => bleChunkSizeForMtu(185, maxChunk: 513),
        throwsArgumentError,
      );
    });
  });
}
