/// A monospaced bitmap font: every glyph fills a [cellWidth] x [cellHeight]
/// cell.
abstract interface class GlyphFont {
  /// Width of every glyph cell in dots.
  int get cellWidth;

  /// Height of every glyph cell in dots.
  int get cellHeight;

  /// Whether this font has a glyph for [rune].
  bool supports(int rune);

  /// The glyph for [rune] as [cellHeight] rows, top row first, or null when
  /// the rune is missing.
  ///
  /// Each row holds [cellWidth] bits; the most significant of them (bit
  /// `cellWidth - 1`) is the leftmost dot, and a set bit is a black dot.
  List<int>? glyph(int rune);
}
