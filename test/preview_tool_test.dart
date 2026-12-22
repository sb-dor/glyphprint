import 'dart:convert';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

import '../tool/preview.dart';

void main() {
  test('encodePbm writes a P4 header followed by the packed rows', () {
    final bitmap = Bitmap(10, 3);
    bitmap.set(0, 0);
    bitmap.set(9, 2);
    final pbm = encodePbm(bitmap);
    final header = ascii.encode('P4\n10 3\n');
    expect(pbm.sublist(0, header.length), header);
    expect(pbm.sublist(header.length), bitmap.toPacked());
    expect(pbm.length, header.length + 2 * 3);
  });

  group('parsePreviewArgs', () {
    test('defaults', () {
      final a = parsePreviewArgs([]);
      expect(a.layout, 'standard');
      expect(a.paper, PaperWidth.mm80);
      expect(a.lang, 'ru');
      expect(a.out, isNull);
    });

    test('valid values', () {
      final a = parsePreviewArgs([
        '--layout',
        'slip',
        '--paper',
        '58',
        '--lang',
        'uz',
        '--out',
        'a.pbm',
      ]);
      expect(a.layout, 'slip');
      expect(a.paper, PaperWidth.mm58);
      expect(a.lang, 'uz');
      expect(a.out, 'a.pbm');
      expect(parsePreviewArgs(['--lang', 'kk']).lang, 'kk');
      expect(parsePreviewArgs(['--lang', 'tg']).lang, 'tg');
      expect(parsePreviewArgs(['--paper', '80']).paper, PaperWidth.mm80);
      expect(parsePreviewArgs(['--layout', 'standard']).layout, 'standard');
    });

    test('rejects unknown values with a usage error', () {
      for (final bad in [
        ['--layout', 'fancy'],
        ['--paper', '70'],
        ['--paper', 'abc'],
        ['--lang', 'xx'],
        ['--bogus'],
        ['--layout'],
      ]) {
        expect(
          () => parsePreviewArgs(bad),
          throwsA(isA<PreviewUsageError>()),
          reason: bad.join(' '),
        );
      }
    });
  });
}
