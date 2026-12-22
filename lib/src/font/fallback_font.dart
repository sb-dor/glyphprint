import 'glyph_font.dart';

/// A [GlyphFont] made of several fonts: each rune comes from the first one
/// that has it.
///
/// Use it to add an optional letter set to the bundled font:
///
/// ```dart
/// GlyphPrinter(
///   paper: PaperWidth.mm80,
///   regularFont: FallbackFont([BitmapFont.regular, BitmapFont.greekRegular]),
///   boldFont: FallbackFont([BitmapFont.bold, BitmapFont.greekBold]),
/// );
/// ```
class FallbackFont implements GlyphFont {
  /// Creates a font that looks runes up in [fonts], in order.
  ///
  /// Throws [ArgumentError] when [fonts] is empty or the cell sizes differ.
  FallbackFont(List<GlyphFont> fonts) : _fonts = List.unmodifiable(fonts) {
    if (_fonts.isEmpty) {
      throw ArgumentError.value(fonts, 'fonts', 'must not be empty');
    }
    for (final font in _fonts) {
      if (font.cellWidth != cellWidth || font.cellHeight != cellHeight) {
        throw ArgumentError.value(
          fonts,
          'fonts',
          'all fonts must have the same cell size',
        );
      }
    }
  }

  final List<GlyphFont> _fonts;

  @override
  int get cellWidth => _fonts.first.cellWidth;

  @override
  int get cellHeight => _fonts.first.cellHeight;

  @override
  bool supports(int rune) => _fonts.any((f) => f.supports(rune));

  @override
  List<int>? glyph(int rune) {
    for (final font in _fonts) {
      final rows = font.glyph(rune);
      if (rows != null) return rows;
    }
    return null;
  }
}
