# Changelog

## 0.2.0 - 2026-12-22

- Printing from web apps: a local bridge and `BridgeTransport`, in the
  repository's `bridge/` folder (not part of the pub.dev package).
- `TcpTransport.disconnect` no longer leaves a socket open when the printer
  never closes its side; it waits up to a second and drops it.
- European Latin in the built-in font (Latin-1, Latin Extended-A, Romanian
  comma-below letters, `₺`, `ẞ`): 447 glyphs per weight.
- Modern Greek as an optional set: `BitmapFont.greekRegular` / `greekBold`,
  joined with the new `FallbackFont`.
- A soft hyphen (U+00AD) is not printed.

## 0.1.2 - 2026-12-22

- Example and preview tool: Tajik receipt and sales slip (`--lang tg`) with
  draft Tajik captions.
- Documentation site: https://sb-dor.github.io/glyphprint/

## 0.1.1 - 2026-12-16

Sales slip.

- `SlipLayout`: logo, big shop name, tagline, brands, slip number, date,
  time, seller, items with article numbers, totals, payment, notes,
  contacts, QR code and a thank-you line. Long text is word-wrapped by the
  layout (never cut mid-word), and the shop name falls back to
  `Receipt.storeName` when the shop profile has no name.
- Items with a negative `discountPct` (a markup) print a `Наценка:` row with
  the percentage and a `+` amount, and the totals get a symmetric markup row;
  `ReceiptLabels.markupLabel`, `ReceiptItem.hasMarkup`. Slip totals are
  computed in whole cents (each line's discount and markup rounded, then
  summed), so subtotal, discount, markup and total rows always add up; zero
  discount and markup rows are not printed.
- Word wrap avoids a lone last word (anti-widow rule).
- `formatMoney` throws `ArgumentError` for amounts of 1e13 or more.
- `ShopProfile` and new optional `Receipt`, `ReceiptItem` and `ReceiptLabels`
  fields; existing receipts and goldens are unchanged.
- Image rows: `PrintRow.image`, `Bitmap.fromRgba`, `Bitmap.fromLuma`,
  `Bitmap.scaledToWidth`; the package takes decoded pixels and never decodes
  PNG or JPEG itself.
- `QrCode` and `QrEcc`: a pure-Dart QR encoder (ISO/IEC 18004, byte mode,
  versions 1-40) producing a `Bitmap`.
- Text rows can scale their height independently (`heightScale`).
- `tool/preview.dart` takes `--layout standard|slip` and rejects unknown
  option values; the example has a sales slip (`buildSlipExampleBytes`).
- `adapters/`: a separate, unpublished Flutter package with compile-checked
  `PrinterTransport` examples for `flutter_blue_plus` and
  `print_bluetooth_thermal`; `example/adapters.md` now points to it.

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
- The font uses the standard Russian letter forms of `в д и й` and Tajik `ӣ`
  (Terminus's own alt variants dv1 and ij1, not its default Bulgarian forms).
- `StandardLayout` prints `Receipt.receiptMessage` (centered, before the
  status label); `DetailedLayout` does not print it.

Known limits:

- On 58 mm paper the layouts keep the ported column widths (price 6, total 8
  characters). Item and total rows shrink their indent so a wide number stays
  on one line; a row that does not fit even without an indent still wraps,
  possibly mid-number.
- `DetailedLayout` prints `Сумма` and `СДАЧА:` where the original package
  printed `Сумм` and `СДАЧА`, and ignores the customer, message and status
  fields.
- Custom fonts must use 12-dot-wide cells; other cell widths are not
  supported by the layouts yet.
- No complex scripts (Arabic-script, Devanagari), Armenian or Georgian.
- Not yet tested on real printers (see `doc/PRINTER_TESTING.md`).
