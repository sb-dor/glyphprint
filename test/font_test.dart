import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

import '../tool/required_runes.dart';

String _hex(int r) => 'U+${r.toRadixString(16).toUpperCase().padLeft(4, '0')}';

void main() {
  final fonts = {'regular': BitmapFont.regular, 'bold': BitmapFont.bold};

  for (final MapEntry(key: name, value: font) in fonts.entries) {
    group(name, () {
      test('is a 12x24 font', () {
        expect(font.cellWidth, 12);
        expect(font.cellHeight, 24);
      });

      test('supports every required rune', () {
        final missing = [
          for (final r in requiredRunes)
            if (!font.supports(r)) '${String.fromCharCode(r)} ${_hex(r)}',
        ];
        expect(missing, isEmpty, reason: 'missing runes: $missing');
      });

      test('every glyph has 24 rows of 12 bits', () {
        for (final r in requiredRunes) {
          final rows = font.glyph(r)!;
          expect(rows, hasLength(24), reason: _hex(r));
          for (final row in rows) {
            expect(row, inInclusiveRange(0, 4095), reason: _hex(r));
          }
        }
      });

      test('A has ink and space is blank', () {
        expect(font.glyph(0x41)!.any((row) => row != 0), isTrue);
        expect(font.glyph(0x20)!.every((row) => row == 0), isTrue);
      });

      test('lowercase в sits at x-height like а, unlike capital В', () {
        int top(int rune) => font.glyph(rune)!.indexWhere((row) => row != 0);
        int inkRows(int rune) => font.glyph(rune)!.where((r) => r != 0).length;
        expect(top(0x0432), 8);
        expect(top(0x0432), top(0x0430));
        expect(inkRows(0x0432), lessThan(inkRows(0x0412)));
      });

      test('emoji is not supported', () {
        expect(font.supports(0x1F600), isFalse);
        expect(font.glyph(0x1F600), isNull);
      });
    });
  }

  test('regular and bold Cyrillic A differ', () {
    expect(
      BitmapFont.regular.glyph(0x0410),
      isNot(BitmapFont.bold.glyph(0x0410)),
    );
  });

  test('BitmapFont built from a map reports its glyphs', () {
    final font = BitmapFont(
      cellWidth: 2,
      cellHeight: 1,
      glyphs: {
        0x41: [2],
      },
    );
    expect(font.supports(0x41), isTrue);
    expect(font.glyph(0x41), [2]);
    expect(font.supports(0x42), isFalse);
    expect(font.glyph(0x42), isNull);
  });
}
