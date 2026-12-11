import 'dart:convert';
import 'dart:typed_data';

import 'data/glyphprint_font_12x24_bold.g.dart';
import 'data/glyphprint_font_12x24_regular.g.dart';
import 'glyph_font.dart';

/// A [GlyphFont] backed by an in-memory map from rune to glyph rows.
class BitmapFont implements GlyphFont {
  /// Creates a font of [cellWidth] x [cellHeight] cells from [glyphs], a map
  /// from rune to [cellHeight] rows of [cellWidth] bits (MSB = leftmost dot).
  BitmapFont({
    required this.cellWidth,
    required this.cellHeight,
    required Map<int, List<int>> glyphs,
  }) : _glyphs = {
         for (final e in glyphs.entries) e.key: List<int>.unmodifiable(e.value),
       };

  /// GlyphprintFont12x24 regular: 12x24 cells, decoded on first use.
  ///
  /// A modified subset of Terminus 24px; see THIRD_PARTY_LICENSES.md.
  static final BitmapFont regular = _decode(glyphprintFont12x24RegularBase64);

  /// GlyphprintFont12x24 bold: 12x24 cells, decoded on first use.
  ///
  /// A modified subset of Terminus 24px bold; see THIRD_PARTY_LICENSES.md.
  static final BitmapFont bold = _decode(glyphprintFont12x24BoldBase64);

  @override
  final int cellWidth;

  @override
  final int cellHeight;

  final Map<int, List<int>> _glyphs;

  @override
  bool supports(int rune) => _glyphs.containsKey(rune);

  @override
  List<int>? glyph(int rune) => _glyphs[rune];

  /// Decodes generated data: records of a 4-byte big-endian rune followed by
  /// 24 big-endian uint16 rows whose high 12 bits are the dots.
  static BitmapFont _decode(String base64Data) {
    const width = 12;
    const height = 24;
    const recordSize = 4 + 2 * height;
    final bytes = base64.decode(base64Data);
    if (bytes.length % recordSize != 0) {
      throw StateError('Corrupt font data: ${bytes.length} bytes');
    }
    final data = ByteData.sublistView(bytes);
    final glyphs = <int, List<int>>{};
    for (var off = 0; off < bytes.length; off += recordSize) {
      final rune = data.getUint32(off);
      glyphs[rune] = [
        for (var i = 0; i < height; i++)
          data.getUint16(off + 4 + 2 * i) >> (16 - width),
      ];
    }
    return BitmapFont(cellWidth: width, cellHeight: height, glyphs: glyphs);
  }
}
