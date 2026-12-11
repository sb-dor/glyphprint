import 'dart:typed_data';

import '../raster/bitmap.dart';

/// ESC/POS command builders for thermal receipt printers.
abstract final class EscPos {
  /// Initialize printer (`ESC @`). Unmodifiable.
  static final Uint8List initialize = Uint8List.fromList([
    0x1B,
    0x40,
  ]).asUnmodifiableView();

  /// Cancel Chinese (double-byte) mode (`FS .`). Unmodifiable.
  static final Uint8List cancelChineseMode = Uint8List.fromList([
    0x1C,
    0x2E,
  ]).asUnmodifiableView();

  /// Feed and partial cut (`GS V B 0`). Unmodifiable.
  static final Uint8List cut = Uint8List.fromList([
    0x1D,
    0x56,
    0x42,
    0x00,
  ]).asUnmodifiableView();

  /// Print and feed [lines] lines (`ESC d n`), clamped to 0..255.
  static Uint8List feed(int lines) =>
      Uint8List.fromList([0x1B, 0x64, lines.clamp(0, 255)]);

  /// Encodes [bitmap] as a sequence of `GS v 0` raster commands, each at most
  /// [bandRows] rows tall (1..255). Emits nothing for a zero-height bitmap.
  ///
  /// Throws [ArgumentError] when [bandRows] is outside 1..255.
  static Uint8List rasterBands(Bitmap bitmap, {int bandRows = 128}) {
    if (bandRows < 1 || bandRows > 255) {
      throw ArgumentError.value(bandRows, 'bandRows', 'must be 1..255');
    }
    final out = BytesBuilder(copy: false);
    final widthBytes = (bitmap.width + 7) ~/ 8;
    for (var start = 0; start < bitmap.height; start += bandRows) {
      final n = start + bandRows > bitmap.height
          ? bitmap.height - start
          : bandRows;
      out.add([
        0x1D, 0x76, 0x30, 0x00, //
        widthBytes & 0xFF, (widthBytes >> 8) & 0xFF,
        n & 0xFF, (n >> 8) & 0xFF,
      ]);
      out.add(bitmap.rows(start, n).toPacked());
    }
    return out.takeBytes();
  }
}
