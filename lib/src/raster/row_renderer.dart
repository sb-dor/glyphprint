import '../font/bitmap_font.dart';
import '../font/glyph_font.dart';
import '../paper_width.dart';
import '../print_row.dart';
import 'bitmap.dart';

/// Renders [PrintRow]s into one paper-wide [Bitmap] using bitmap fonts.
class RowRenderer {
  /// Creates a renderer for [paper]. Fonts default to [BitmapFont.regular]
  /// and [BitmapFont.bold].
  RowRenderer({required this.paper, GlyphFont? regular, GlyphFont? bold})
    : regular = regular ?? BitmapFont.regular,
      bold = bold ?? BitmapFont.bold;

  /// The paper the output is laid out for.
  final PaperWidth paper;

  /// Font for normal rows.
  final GlyphFont regular;

  /// Font for bold rows.
  final GlyphFont bold;

  /// Renders [rows] top to bottom into a bitmap [PaperWidth.dots] wide.
  Bitmap render(List<PrintRow> rows) {
    final lines = <_Line>[];
    var height = 0;
    for (final row in rows) {
      if (row.spacerDots > 0) {
        lines.add(_Line.spacer(row.spacerDots));
        height += row.spacerDots;
        continue;
      }
      final img = row.image;
      if (img != null) {
        if (img.width == 0 || img.height == 0) continue;
        final fitted = img.width > paper.dots
            ? img.scaledToWidth(paper.dots)
            : img;
        lines.add(_Line.image(fitted, row.align));
        height += fitted.height;
        continue;
      }
      final font = row.bold ? bold : regular;
      final scale = row.scale < 1 ? 1 : row.scale;
      final hs = (row.heightScale ?? scale) < 1
          ? 1
          : (row.heightScale ?? scale);
      for (final runes in _layout(row.text, scale)) {
        lines.add(_Line(runes, font, scale, hs, row.align));
        height += font.cellHeight * hs;
      }
    }
    final out = Bitmap(paper.dots, height);
    var y = 0;
    for (final line in lines) {
      y += line.draw(out, y, paper.dots);
    }
    return out;
  }

  /// Splits [text] into lines of runes: hard wrap at the column capacity,
  /// `\n` ends a line, `\r` is dropped (so `\r\n` is one line break),
  /// `\t` and the no-break spaces U+00A0 and U+202F become a space,
  /// zero-width runes are dropped.
  List<List<int>> _layout(String text, int scale) {
    final capacity = (paper.cols ~/ scale).clamp(1, paper.cols);
    final lines = <List<int>>[];
    var current = <int>[];
    for (final r in text.runes) {
      if (r == 0x0A) {
        lines.add(current);
        current = <int>[];
        continue;
      }
      if (r == 0x0D || _isZeroWidth(r)) continue;
      if (current.length == capacity) {
        lines.add(current);
        current = <int>[];
      }
      current.add(_isSpace(r) ? 0x20 : r);
    }
    lines.add(current);
    return lines;
  }

  static bool _isSpace(int r) => r == 0x09 || r == 0x00A0 || r == 0x202F;

  static bool _isZeroWidth(int r) =>
      (r >= 0x200B && r <= 0x200F) || r == 0xFEFF;
}

class _Line {
  _Line(this.runes, this.font, this.scale, this.vScale, this.align)
    : spacer = 0,
      picture = null;
  _Line.spacer(this.spacer)
    : runes = const [],
      font = null,
      scale = 1,
      vScale = 1,
      align = RowAlign.left,
      picture = null;
  _Line.image(Bitmap this.picture, this.align)
    : runes = const [],
      font = null,
      scale = 1,
      vScale = 1,
      spacer = 0;

  final List<int> runes;
  final GlyphFont? font;
  final int scale;
  final int vScale;
  final RowAlign align;
  final int spacer;
  final Bitmap? picture;

  /// Draws at [y]; returns the line height in dots.
  int draw(Bitmap out, int y, int paperDots) {
    final pic = picture;
    if (pic != null) {
      final x = align == RowAlign.center ? (paperDots - pic.width) ~/ 2 : 0;
      out.blit(pic, x, y);
      return pic.height;
    }
    final f = font;
    if (f == null) return spacer;
    final cw = f.cellWidth * scale;
    var x = 0;
    if (align == RowAlign.center) x = (paperDots - runes.length * cw) ~/ 2;
    for (final r in runes) {
      _drawCell(out, f, r, x, y);
      x += cw;
    }
    return f.cellHeight * vScale;
  }

  void _drawCell(Bitmap out, GlyphFont f, int rune, int x0, int y0) {
    final rows = f.glyph(rune) ?? _placeholder(f.cellWidth, f.cellHeight);
    final w = f.cellWidth;
    for (var gy = 0; gy < f.cellHeight; gy++) {
      final bits = rows[gy];
      if (bits == 0) continue;
      for (var gx = 0; gx < w; gx++) {
        if ((bits >> (w - 1 - gx)) & 1 == 0) continue;
        for (var dy = 0; dy < vScale; dy++) {
          for (var dx = 0; dx < scale; dx++) {
            out.set(x0 + gx * scale + dx, y0 + gy * vScale + dy);
          }
        }
      }
    }
  }
}

/// The glyph drawn for a rune the font lacks: a hollow box with a 1-dot
/// outline, inset 2 dots from every cell edge.
List<int> _placeholder(int width, int height) {
  const inset = 2;
  final rows = List<int>.filled(height, 0);
  final left = inset, right = width - 1 - inset;
  final top = inset, bottom = height - 1 - inset;
  if (right < left || bottom < top) return rows;
  var full = 0;
  for (var x = left; x <= right; x++) {
    full |= 1 << (width - 1 - x);
  }
  final sides = (1 << (width - 1 - left)) | (1 << (width - 1 - right));
  for (var y = top; y <= bottom; y++) {
    rows[y] = (y == top || y == bottom) ? full : sides;
  }
  return rows;
}
