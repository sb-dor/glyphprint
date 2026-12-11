# Changelog

## 0.1.0

First version.

- Pure Dart, no runtime dependencies, no Flutter; everything except
  `TcpTransport` also works on the web.
- Raster-only printing: text is drawn into a bitmap and sent as ESC/POS
  `GS v 0` bands, so no printer code page is needed.
- Built-in 12x24 bitmap font (regular and bold) derived from Terminus
  (SIL OFL 1.1), 229 glyphs per weight: Russian, Uzbek (Cyrillic and Latin
  with `ʻ ʼ`), Kazakh, Tajik, Kyrgyz, Azerbaijani, Ukrainian and Belarusian
  letters, and `₸ ₼ ₽ ₴`.
- Receipt model, `StandardLayout` and `DetailedLayout`, 58 mm and 80 mm
  paper, `ReceiptLabels` (Russian preset `ReceiptLabels.ru`).
- `GlyphPrinter` (render, `renderBitmap`, print), custom `GlyphFont` support.
- `PrinterTransport` port, `sendInChunks`, optional `TcpTransport` (port 9100).
- `tool/preview.dart` renders a receipt as text or a PBM file.

Known limits:

- On 58 mm paper the layouts keep the ported column widths (price 6, total 8
  characters), so long numbers wrap mid-number.
- `DetailedLayout` prints `Сумма` and `СДАЧА:` where the original package
  printed `Сумм` and `СДАЧА`, and ignores customer and status fields.
- Custom fonts must use 12-dot-wide cells; other cell widths are not
  supported by the layouts yet.
- No complex scripts (Arabic-script, Devanagari), Armenian or Georgian.
- Not yet tested on real printers (see `docs/PRINTER_TESTING.md`).
