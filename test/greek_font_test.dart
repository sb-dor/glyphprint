import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

import '../tool/required_runes.dart';

/// Ink dots of [text] drawn with [font].
int _ink(GlyphFont font, String text) {
  final bitmap = RowRenderer(
    paper: PaperWidth.mm58,
    regular: font,
    bold: font,
  ).render([PrintRow(text)]);
  var ink = 0;
  for (var y = 0; y < bitmap.height; y++) {
    for (var x = 0; x < bitmap.width; x++) {
      if (bitmap.pixel(x, y)) ink++;
    }
  }
  return ink;
}

void main() {
  final greek = {
    'regular': BitmapFont.greekRegular,
    'bold': BitmapFont.greekBold,
  };
  greek.forEach((name, font) {
    test('$name Greek set holds every modern Greek letter', () {
      expect(font.cellWidth, 12);
      expect(font.cellHeight, 24);
      final missing = [
        for (final r in greekRunes)
          if (!font.supports(r)) String.fromCharCode(r),
      ];
      expect(missing, isEmpty);
      for (final r in 'ΑΒΓΔΩαβγδωάέήίόύώΆΈ'.runes) {
        expect(font.supports(r), isTrue, reason: String.fromCharCode(r));
      }
    });
  });

  test('the main fonts do not carry Greek', () {
    expect(BitmapFont.regular.supports(0x03A9), isFalse);
    expect(BitmapFont.bold.supports(0x03B1), isFalse);
  });

  test('FallbackFont takes each rune from the first font that has it', () {
    final font = FallbackFont([BitmapFont.regular, BitmapFont.greekRegular]);
    expect(font.cellWidth, 12);
    expect(font.cellHeight, 24);
    expect(font.glyph(0x41), BitmapFont.regular.glyph(0x41));
    expect(font.glyph(0x03A9), BitmapFont.greekRegular.glyph(0x03A9));
    expect(font.supports(0x03A9), isTrue);
    expect(font.supports(0x1F600), isFalse);
    expect(font.glyph(0x1F600), isNull);
  });

  test('FallbackFont draws Greek that the main font alone cannot', () {
    final font = FallbackFont([BitmapFont.regular, BitmapFont.greekRegular]);
    expect(_ink(font, 'Ψωμί'), isNot(_ink(BitmapFont.regular, 'Ψωμί')));
  });

  test('FallbackFont rejects an empty list and mixed cell sizes', () {
    expect(() => FallbackFont([]), throwsArgumentError);
    final small = BitmapFont(cellWidth: 2, cellHeight: 2, glyphs: {});
    expect(
      () => FallbackFont([BitmapFont.regular, small]),
      throwsArgumentError,
    );
  });

  test('a soft hyphen stays invisible now that the font has a glyph', () {
    expect(
      _ink(BitmapFont.regular, 'ab\u00ADcd'),
      _ink(BitmapFont.regular, 'abcd'),
    );
  });
}
