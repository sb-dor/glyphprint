/// Supported thermal paper widths.
enum PaperWidth {
  /// 58 mm paper (384 dots, 32 columns).
  mm58(58, 384, 32),

  /// 80 mm paper (576 dots, 48 columns).
  mm80(80, 576, 48);

  const PaperWidth(this.mm, this.dots, this.cols);

  /// Paper width in millimetres.
  final num mm;

  /// Printable width in dots.
  final int dots;

  /// Characters per line with the default font.
  final int cols;

  /// Maps a millimetre value to a width: 58 gives [mm58], anything else
  /// (including `null`) gives [mm80].
  static PaperWidth fromMm(int? mm) => mm == 58 ? mm58 : mm80;
}
