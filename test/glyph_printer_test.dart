import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

class _NoRows implements ReceiptLayout {
  const _NoRows();

  @override
  List<PrintRow> build(Receipt r, PaperWidth p, ReceiptLabels l) => const [];
}

class FakeTransport implements PrinterTransport {
  FakeTransport({this.failConnect, this.failSend, this.failDisconnect});

  final Object? failConnect;
  final Object? failSend;
  final Object? failDisconnect;
  final List<String> calls = [];
  final List<Uint8List> sent = [];

  @override
  String get displayName => 'fake';

  @override
  bool get isConnected => false;

  @override
  Future<void> connect() async {
    calls.add('connect');
    if (failConnect != null) throw failConnect!;
  }

  @override
  Future<void> send(Uint8List data) async {
    calls.add('send');
    sent.add(data);
    if (failSend != null) throw failSend!;
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    if (failDisconnect != null) throw failDisconnect!;
  }
}

Receipt receipt({int items = 2, double price = 10}) => Receipt(
  storeName: 'Store',
  printedAt: DateTime(2026, 4, 15, 15, 13),
  items: [
    for (var i = 0; i < items; i++)
      ReceiptItem(
        id: '$i',
        label: 'Item $i',
        unit: 'pcs',
        price: price,
        qty: 1,
      ),
  ],
);

bool startsWith(List<int> data, List<int> prefix, [int at = 0]) {
  if (data.length < at + prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (data[at + i] != prefix[i]) return false;
  }
  return true;
}

bool contains(List<int> data, List<int> needle) {
  for (var i = 0; i + needle.length <= data.length; i++) {
    if (startsWith(data, needle, i)) return true;
  }
  return false;
}

/// Parses consecutive GS v 0 blocks starting at [offset].
({List<({int widthBytes, int rows})> bands, int end}) parseBands(
  Uint8List data,
  int offset,
) {
  final bands = <({int widthBytes, int rows})>[];
  var p = offset;
  while (startsWith(data, [0x1D, 0x76, 0x30, 0x00], p)) {
    final w = data[p + 4] | (data[p + 5] << 8);
    final h = data[p + 6] | (data[p + 7] << 8);
    bands.add((widthBytes: w, rows: h));
    p += 8 + w * h;
  }
  return (bands: bands, end: p);
}

void main() {
  group('render', () {
    test('starts with init, contains raster, ends with feed then cut', () {
      final out = GlyphPrinter().render(receipt());
      expect(startsWith(out, [0x1B, 0x40]), isTrue);
      expect(contains(out, [0x1D, 0x76, 0x30, 0x00]), isTrue);
      final tail = out.sublist(out.length - 7);
      expect(tail, [0x1B, 0x64, 0x04, 0x1D, 0x56, 0x42, 0x00]);
    });

    test('without cut and feed ends with raster bytes', () {
      final p = GlyphPrinter(cut: false, feedLines: 0);
      final out = p.render(receipt());
      final parsed = parseBands(out, 2);
      expect(parsed.end, out.length);
    });

    test('feed only / cut only', () {
      final feedOnly = GlyphPrinter(cut: false).render(receipt());
      expect(feedOnly.sublist(feedOnly.length - 3), [0x1B, 0x64, 0x04]);
      final cutOnly = GlyphPrinter(feedLines: 0).render(receipt());
      expect(cutOnly.sublist(cutOnly.length - 4), [0x1D, 0x56, 0x42, 0x00]);
      expect(contains(cutOnly, [0x1B, 0x64]), isFalse);
    });

    test('cancelChineseMode goes right after initialize, off by default', () {
      final on = GlyphPrinter(cancelChineseMode: true).render(receipt());
      expect(startsWith(on, [0x1B, 0x40, 0x1C, 0x2E]), isTrue);
      final off = GlyphPrinter().render(receipt());
      expect(contains(off, [0x1C, 0x2E]), isFalse);
    });

    test('raster width bytes differ per paper', () {
      final p58 = GlyphPrinter(paper: PaperWidth.mm58).render(receipt());
      final p80 = GlyphPrinter(paper: PaperWidth.mm80).render(receipt());
      expect(p58.sublist(2, 8), [0x1D, 0x76, 0x30, 0x00, 0x30, 0x00]);
      expect(p80.sublist(2, 8), [0x1D, 0x76, 0x30, 0x00, 0x48, 0x00]);
    });

    test('render returns a fresh, mutable list every time', () {
      final p = GlyphPrinter(layout: const _NoRows(), feedLines: 0, cut: false);
      final first = p.render(receipt());
      expect(first, [0x1B, 0x40]);
      first[0] = 0;
      expect(p.render(receipt()), [0x1B, 0x40]);
      expect(EscPos.initialize, [0x1B, 0x40]);
    });

    test('empty receipt renders and ends with the cut', () {
      final out = GlyphPrinter().render(receipt(items: 0));
      expect(startsWith(out, [0x1B, 0x40]), isTrue);
      expect(out.sublist(out.length - 4), [0x1D, 0x56, 0x42, 0x00]);
    });

    test('300 items are cut into bands of at most 128 rows', () {
      final printer = GlyphPrinter();
      final r = receipt(items: 300);
      final bitmap = printer.renderBitmap(r);
      final out = printer.render(r);
      final sw = Stopwatch()..start();
      printer.render(r);
      sw.stop();
      // ignore: avoid_print
      print('300-item render: ${sw.elapsedMilliseconds} ms');
      final parsed = parseBands(out, 2);
      expect(parsed.bands.length, greaterThan(1));
      expect(parsed.bands.every((b) => b.rows >= 1 && b.rows <= 128), isTrue);
      expect(parsed.bands.every((b) => b.widthBytes == 72), isTrue);
      expect(parsed.bands.fold<int>(0, (s, b) => s + b.rows), bitmap.height);
      expect(out.sublist(parsed.end), [
        0x1B,
        0x64,
        0x04,
        0x1D,
        0x56,
        0x42,
        0x00,
      ]);
    });

    test('renderBitmap uses paper width', () {
      expect(GlyphPrinter().renderBitmap(receipt()).width, 576);
      expect(
        GlyphPrinter(paper: PaperWidth.mm58).renderBitmap(receipt()).width,
        384,
      );
    });
  });

  group('constructor validation', () {
    test('bandRows must be 1..255', () {
      expect(() => GlyphPrinter(bandRows: 0), throwsArgumentError);
      expect(() => GlyphPrinter(bandRows: 256), throwsArgumentError);
      expect(GlyphPrinter(bandRows: 255), isNotNull);
      expect(GlyphPrinter(bandRows: 1), isNotNull);
    });

    test('feedLines must be 0..255', () {
      expect(() => GlyphPrinter(feedLines: -1), throwsArgumentError);
      expect(() => GlyphPrinter(feedLines: 256), throwsArgumentError);
      expect(GlyphPrinter(feedLines: 255), isNotNull);
      expect(GlyphPrinter(feedLines: 0), isNotNull);
    });
  });

  group('print', () {
    test('connect, send, disconnect in order with render bytes', () async {
      final t = FakeTransport();
      final p = GlyphPrinter();
      final r = receipt();
      await p.print(r, via: t);
      expect(t.calls, ['connect', 'send', 'disconnect']);
      expect(t.sent.single, p.render(r));
    });

    test(
      'send failure with disconnect failure rethrows the original',
      () async {
        final t = FakeTransport(
          failSend: StateError('x'),
          failDisconnect: Exception('d'),
        );
        await expectLater(
          GlyphPrinter().print(receipt(), via: t),
          throwsA(isA<StateError>()),
        );
        expect(t.calls, ['connect', 'send', 'disconnect']);
      },
    );

    test('only disconnect failing throws the disconnect error', () async {
      final t = FakeTransport(failDisconnect: FormatException('d'));
      await expectLater(
        GlyphPrinter().print(receipt(), via: t),
        throwsA(isA<FormatException>()),
      );
    });

    test('disconnect is still attempted after a failed connect', () async {
      final t = FakeTransport(failConnect: StateError('c'));
      await expectLater(
        GlyphPrinter().print(receipt(), via: t),
        throwsA(isA<StateError>()),
      );
      expect(t.calls, ['connect', 'disconnect']);
    });

    test('original error keeps its stack trace', () async {
      final t = FakeTransport(
        failSend: StateError('x'),
        failDisconnect: Exception('d'),
      );
      try {
        await GlyphPrinter().print(receipt(), via: t);
        fail('should throw');
      } on StateError catch (_, st) {
        expect(st.toString(), isNotEmpty);
      }
    });

    test('a render error never opens a connection', () async {
      final t = FakeTransport();
      await expectLater(
        GlyphPrinter().print(receipt(price: double.nan), via: t),
        throwsArgumentError,
      );
      expect(t.calls, isEmpty);
    });
  });
}
