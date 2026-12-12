import 'raster/bitmap.dart';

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
    this.heightScale,
    this.align = RowAlign.left,
  }) : spacerDots = 0,
       image = null;

  /// An image row: [bitmap] is drawn as is (scaled down when wider than the
  /// paper), aligned by [align].
  const PrintRow.image(Bitmap this.image, {this.align = RowAlign.center})
    : text = '',
      bold = false,
      scale = 1,
      heightScale = null,
      spacerDots = 0;

  /// A blank vertical gap of [dots] dots.
  const PrintRow.spacer(int dots)
    : text = '',
      bold = false,
      scale = 1,
      heightScale = null,
      align = RowAlign.left,
      image = null,
      spacerDots = dots;

  /// The text to print (empty for spacers).
  final String text;

  /// Whether the text is printed bold.
  final bool bold;

  /// Integer size multiplier for the text width (and its height unless
  /// [heightScale] is set). Values below 1 count as 1.
  final int scale;

  /// Integer height multiplier, independent of [scale]; null means the
  /// same as [scale]. Values below 1 count as 1.
  final int? heightScale;

  /// Horizontal alignment.
  final RowAlign align;

  /// Height of the gap in dots; 0 for text rows.
  final int spacerDots;

  /// The picture of an image row; null for text rows and spacers.
  final Bitmap? image;
}
