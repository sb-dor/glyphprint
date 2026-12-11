/// Horizontal alignment of a [PrintRow].
enum RowAlign {
  /// Align to the left edge.
  left,

  /// Center on the paper.
  center,
}

/// One printable line, or a vertical spacer.
class PrintRow {
  /// A text row.
  const PrintRow(
    this.text, {
    this.bold = false,
    this.scale = 1,
    this.align = RowAlign.left,
  }) : spacerDots = 0;

  /// A blank vertical gap of [dots] dots.
  const PrintRow.spacer(int dots)
    : text = '',
      bold = false,
      scale = 1,
      align = RowAlign.left,
      spacerDots = dots;

  /// The text to print (empty for spacers).
  final String text;

  /// Whether the text is printed bold.
  final bool bold;

  /// Integer size multiplier for the text.
  final int scale;

  /// Horizontal alignment.
  final RowAlign align;

  /// Height of the gap in dots; 0 for text rows.
  final int spacerDots;
}
