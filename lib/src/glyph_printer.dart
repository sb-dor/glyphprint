import 'dart:typed_data';

import 'escpos/escpos.dart';
import 'font/glyph_font.dart';
import 'layout/receipt_layout.dart';
import 'layout/standard_layout.dart';
import 'model/receipt.dart';
import 'model/receipt_labels.dart';
import 'paper_width.dart';
import 'raster/bitmap.dart';
import 'raster/row_renderer.dart';
import 'transport/printer_transport.dart';

/// Renders a [Receipt] to ESC/POS raster bytes and prints it.
///
/// The text is drawn into a bitmap with built-in fonts, so the printer needs
/// no code page or font support.
///
/// ```dart
/// final printer = GlyphPrinter(paper: PaperWidth.mm58);
/// await printer.print(receipt, via: TcpTransport(host: '192.168.1.50'));
/// ```
class GlyphPrinter {
  /// Creates a printer.
  ///
  /// [bandRows] (1..255) is the number of raster rows per `GS v 0` command and
  /// [feedLines] (0..255) the lines fed after the receipt. Throws
  /// [ArgumentError] if either is out of range.
  ///
  /// [cancelChineseMode] sends `FS .` after initialisation. Some models (the
  /// MPT-II / PP583E class) start in a GB18030 mode and ignore or misbehave
  /// on commands until it is cancelled; the output is raster-only, so the
  /// mode never changes how letters print. It is off by default because
  /// printers that do not know the command can print a stray character;
  /// enable it if a model needs it.
  GlyphPrinter({
    this.paper = PaperWidth.mm80,
    this.layout = const StandardLayout(),
    this.labels = ReceiptLabels.ru,
    this.regularFont,
    this.boldFont,
    this.bandRows = 128,
    this.feedLines = 4,
    this.cut = true,
    this.cancelChineseMode = false,
  }) {
    if (bandRows < 1 || bandRows > 255) {
      throw ArgumentError.value(bandRows, 'bandRows', 'must be 1..255');
    }
    if (feedLines < 0 || feedLines > 255) {
      throw ArgumentError.value(feedLines, 'feedLines', 'must be 0..255');
    }
  }

  /// Paper width.
  final PaperWidth paper;

  /// Layout that turns a receipt into rows.
  final ReceiptLayout layout;

  /// Captions used by the layout.
  final ReceiptLabels labels;

  /// Font for regular rows; the built-in one when null.
  final GlyphFont? regularFont;

  /// Font for bold rows; the built-in one when null.
  final GlyphFont? boldFont;

  /// Raster rows per `GS v 0` command (1..255).
  final int bandRows;

  /// Lines fed after the receipt (0..255); nothing is sent when 0.
  final int feedLines;

  /// Whether to send a cut command at the end.
  final bool cut;

  /// Whether to send `FS .` (cancel Chinese mode) after initialisation.
  final bool cancelChineseMode;

  /// Renders [receipt] to a bitmap without any printer commands.
  ///
  /// Use it to preview a receipt (for example with `Bitmap.toDebugString`);
  /// [render] calls it.
  Bitmap renderBitmap(Receipt receipt) {
    final rows = layout.build(receipt, paper, labels);
    return RowRenderer(
      paper: paper,
      regular: regularFont,
      bold: boldFont,
    ).render(rows);
  }

  /// Renders [receipt] to the bytes to send to the printer. Every call
  /// returns a new list that the caller may modify.
  Uint8List render(Receipt receipt) {
    final bitmap = renderBitmap(receipt);
    // Copying builder: the result never aliases the shared EscPos constants.
    final out = BytesBuilder()..add(EscPos.initialize);
    if (cancelChineseMode) out.add(EscPos.cancelChineseMode);
    out.add(EscPos.rasterBands(bitmap, bandRows: bandRows));
    if (feedLines > 0) out.add(EscPos.feed(feedLines));
    if (cut) out.add(EscPos.cut);
    return out.takeBytes();
  }

  /// Renders [receipt] and prints it through [via].
  ///
  /// The receipt is rendered before connecting, so a layout error never opens
  /// a connection. The transport is always disconnected afterwards. If the
  /// connect or send failed and the disconnect fails as well, the original
  /// error is rethrown; if only the disconnect fails, its error is thrown.
  Future<void> print(Receipt receipt, {required PrinterTransport via}) async {
    final bytes = render(receipt);
    Object? error;
    StackTrace? stack;
    try {
      await via.connect();
      await via.send(bytes);
    } catch (e, st) {
      error = e;
      stack = st;
    }
    try {
      await via.disconnect();
    } catch (e, st) {
      if (error == null) Error.throwWithStackTrace(e, st);
    }
    if (error != null) Error.throwWithStackTrace(error, stack!);
  }
}
