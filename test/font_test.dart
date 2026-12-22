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

      test('A is aligned to the cell: no ink in rows 0..3 or below 18', () {
        final rows = font.glyph(0x41)!;
        for (var y = 0; y < 4; y++) {
          expect(rows[y], 0, reason: 'row $y');
        }
        for (var y = 19; y < 24; y++) {
          expect(rows[y], 0, reason: 'row $y');
        }
      });

      test('д is the Russian form: not Latin g, feet below the baseline', () {
        final de = font.glyph(0x0434)!;
        expect(de, isNot(font.glyph(0x67)));
        expect(de.sublist(19).any((row) => row != 0), isTrue);
        // The capital Д has feet below the baseline too.
        expect(font.glyph(0x0414)!.sublist(19).any((r) => r != 0), isTrue);
      });

      test('и is the Russian form, not Latin u', () {
        expect(font.glyph(0x0438), isNot(font.glyph(0x75)));
      });

      test('й and Tajik ӣ are и with a mark, not u with a mark', () {
        final i = font.glyph(0x0438)!;
        final u = font.glyph(0x75)!;
        for (final r in [0x0439, 0x04E3]) {
          final body = font.glyph(r)!.sublist(8);
          expect(body, i.sublist(8), reason: _hex(r));
          expect(body, isNot(u.sublist(8)), reason: _hex(r));
        }
      });

      test('emoji is not supported', () {
        expect(font.supports(0x1F600), isFalse);
        expect(font.glyph(0x1F600), isNull);
      });
    });
  }

  group('European Latin', () {
    const samples = {
      'en': '£ © ® ™',
      'es': '¿¡ñÑáéíóúÁÉÍÓÚüÜ',
      'fr': 'àâæçéèêëîïôœùûüÿŒÆ«»‹›',
      'de': 'äöüÄÖÜßẞ',
      'pt': 'ãõÃÕâêôáàéíóúç',
      'it': 'àèéìíîòóùú',
      'tr': 'çÇğĞıİöÖşŞüÜ₺',
      'pl': 'ąĄćĆęĘłŁńŃóÓśŚźŹżŻ',
      'nl': 'ĳëïöüé',
      'cs/sk/hu/ro': 'čďěňřšťůžĺľŕőűăâîșțȘȚ',
      'baltic/north': 'āēīūģķļņėįųåøÅØ',
    };
    samples.forEach((lang, text) {
      test('both weights cover $lang', () {
        for (final font in [BitmapFont.regular, BitmapFont.bold]) {
          final missing = [
            for (final r in text.runes)
              if (!font.supports(r)) '${String.fromCharCode(r)} ${_hex(r)}',
          ];
          expect(missing, isEmpty);
        }
      });
    });
  });

  test('regular and bold Cyrillic A differ', () {
    expect(
      BitmapFont.regular.glyph(0x0410),
      isNot(BitmapFont.bold.glyph(0x0410)),
    );
  });

  test('BitmapFont rejects glyphs with the wrong row count', () {
    expect(
      () => BitmapFont(
        cellWidth: 2,
        cellHeight: 2,
        glyphs: {
          0x41: [1],
        },
      ),
      throwsArgumentError,
    );
  });

  test('BitmapFont rejects rows outside 0..(1 << cellWidth) - 1', () {
    for (final bad in [4, -1]) {
      expect(
        () => BitmapFont(
          cellWidth: 2,
          cellHeight: 1,
          glyphs: {
            0x41: [bad],
          },
        ),
        throwsArgumentError,
        reason: '$bad',
      );
    }
    expect(
      BitmapFont(
        cellWidth: 2,
        cellHeight: 1,
        glyphs: {
          0x41: [3],
        },
      ).glyph(0x41),
      [3],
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
