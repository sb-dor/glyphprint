# glyphprint

[![CI](https://github.com/sb-dor/glyphprint/actions/workflows/ci.yml/badge.svg)](https://github.com/sb-dor/glyphprint/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Docs](https://img.shields.io/badge/docs-sb--dor.github.io%2Fglyphprint-informational)](https://sb-dor.github.io/glyphprint/)

Prints receipts on ESC/POS thermal printers in Russian, Uzbek, Kazakh and
other Cyrillic and Latin-based languages, without depending on the printer's
code pages. Pure Dart, no runtime dependencies, no Flutter.

## What it prints

The images below are the exact bitmaps the package sends to the printer (one
dot = one pixel), made with `dart run tool/preview.dart --paper 58|80
--lang ru|kk|uz|tg --out file.pbm`. The sales slip pictures are further down.

| 80 mm, Russian | 58 mm, Russian |
|---|---|
| ![80 mm receipt in Russian](doc/images/receipt-ru-80mm.png) | ![58 mm receipt in Russian](doc/images/receipt-ru-58mm.png) |

| 80 mm, Kazakh | 58 mm, Uzbek (Latin) |
|---|---|
| ![80 mm receipt in Kazakh](doc/images/receipt-kk-80mm.png) | ![58 mm receipt in Uzbek](doc/images/receipt-uz-58mm.png) |

| 80 mm, Tajik | 58 mm, Tajik |
|---|---|
| ![80 mm receipt in Tajik](doc/images/receipt-tg-80mm.png) | ![58 mm receipt in Tajik](doc/images/receipt-tg-58mm.png) |

Also in `doc/images/`: `receipt-kk-58mm.png`, `receipt-uz-80mm.png`.

## Why

Cheap thermal printers ship with different code pages and often lack the
letters of Central Asian languages (`Ә Ғ Қ Ң Ө Ұ Ү Һ`, `ʻ ʼ`, `₸`). Text
sent as bytes comes out wrong or as Chinese characters. glyphprint draws
everything itself: the receipt is rendered with a built-in bitmap font into
an image and sent as ESC/POS raster commands (`GS v 0`). There is no
code-page text mode in version 1.

## Quick start

```dart
import 'package:glyphprint/glyphprint.dart';

Future<void> main() async {
  final receipt = Receipt(
    storeName: 'Магазин «Ёлочка»',
    printedAt: DateTime(2026, 12, 11, 14, 30),
    cash: 100000,
    items: const [
      ReceiptItem(id: '1', label: 'Хлеб белый', unit: 'шт', price: 4000, qty: 2),
      ReceiptItem(
        id: '2', label: 'Молоко 3,2%', unit: 'л',
        price: 12500, qty: 1.5, discountPct: 5,
      ),
    ],
  );
  final printer = GlyphPrinter(paper: PaperWidth.mm80);
  await printer.print(receipt, via: TcpTransport(host: '192.168.1.100'));
}
```

Without a printer: `printer.render(receipt)` returns the bytes and
`printer.renderBitmap(receipt)` the image. `dart run tool/preview.dart
[--layout standard|slip] [--paper 58|80] [--out file.pbm] [--lang ru|kk|uz|tg]` prints the example
receipt as text, or writes a PBM image. The runnable version of this example
(with Kazakh, Uzbek and Tajik receipts) is `example/glyphprint_example.dart`.

## Sales slip: logo, QR, shop profile

`SlipLayout` prints a "sales slip": the shop's logo, a big shop name, tagline
and brands, the slip number, date, time and seller, the items with their
article numbers, totals, payment, two notes, contacts, a QR code and a
thank-you line. Everything is optional; a field you leave out prints
nothing, not even its label.

```dart
final slip = Receipt(
  storeName: 'DEMO.AUTO', // printed only when `shop` has no name
  printedAt: DateTime(2026, 12, 11, 14, 30),
  slipNumber: 'ЧК-20261211-000417',
  seller: 'Иван Петров',
  paymentMethod: 'наличными',
  items: const [
    ReceiptItem(id: '1', label: 'Масляный фильтр', unit: 'шт',
        price: 2500, qty: 2, sku: 'OF-1042'),
  ],
  shop: ShopProfile(
    name: 'DEMO.AUTO',
    logo: logo, // a Bitmap, see below
    tagline: 'ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО',
    phone: '+000 000 00 00 00',
    qrLink: 'https://example.com/shop',
  ),
);
final printer = GlyphPrinter(
  paper: PaperWidth.mm58,
  layout: const SlipLayout(),
  labels: const ReceiptLabels(currency: 'сом.'),
);
```

| 80 mm, Russian | 58 mm, Russian | 58 mm, Uzbek (Latin) |
|---|---|---|
| ![80 mm sales slip in Russian](doc/images/slip-ru-80mm.png) | ![58 mm sales slip in Russian](doc/images/slip-ru-58mm.png) | ![58 mm sales slip in Uzbek](doc/images/slip-uz-58mm.png) |

| 80 mm, Tajik | 58 mm, Tajik |
|---|---|
| ![80 mm sales slip in Tajik](doc/images/slip-tg-80mm.png) | ![58 mm sales slip in Tajik](doc/images/slip-tg-58mm.png) |

The Tajik captions in the example are a draft and need a native speaker's
review.

Made with `dart run tool/preview.dart --layout slip --paper 58|80 --lang
ru|kk|uz|tg --out file.pbm`; the shop and its logo in the example are made up.

- The logo is a `Bitmap`. glyphprint does not decode PNG or JPEG: your app
  decodes the file and passes the pixels, for example
  `Bitmap.fromRgba(w, h, rgba, maxWidth: 384)` (or `Bitmap.fromLuma`), which
  scales the image down to the paper and reduces it to one bit. An image
  wider than the paper is scaled down, and an empty or all-white one prints
  nothing. `example/glyphprint_example.dart` draws a logo in code instead.
- The QR code is encoded by the package (ISO/IEC 18004, UTF-8 bytes) and
  printed as an ordinary image, so it works on any printer, not only those
  with a QR command. `QrCode.encode(text).toBitmap()` gives it as a `Bitmap`
  if you want one elsewhere. A `qrLink` is skipped (no QR, no caption) when
  it is empty, not http(s), has no host (`https://` alone), longer than 256
  characters, or contains spaces or non-ASCII characters: percent-encode
  such links first.
- The big shop name is the 12x24 font scaled up, so it looks blocky. For a
  smooth look put the shop name into the logo image.
- Long text is word-wrapped by the layout, and an amount that does not fit
  beside its label moves to its own row. A last line of one word pulls the
  previous line's last word down with it (when that line has at least three
  words and the pair still fits), so no single word is left alone. A no-break space (U+00A0) keeps two
  words together, for example `3\u00A0дней`.
- Any image can also be a row of your own layout: `PrintRow.image`.
- Slip captions come from `ReceiptLabels` (the `slip...`, `...Label` fields,
  `contactWith` and `thanks`); the defaults are Russian.

## Transport

glyphprint sends nothing by itself except through the `PrinterTransport`
interface you implement, or the optional `TcpTransport` (TCP port 9100, not
available on the web). There is no Bluetooth or USB code and no printer
discovery.

**Web apps** cannot open TCP sockets; they print through the bridge, see below.

```dart
abstract interface class PrinterTransport {
  String get displayName;
  bool get isConnected;
  Future<void> connect();
  Future<void> send(Uint8List data);
  Future<void> disconnect();
}
```

Contract: `send` must not complete until the bytes have left the device,
because `GlyphPrinter.print` disconnects right after it. Raster receipts are
large (about 43 KB for 600 rows at 80 mm), so on BLE and other small-buffer
links use `sendInChunks` (chunk size, optional pause). The contract and a
`Socket` example are in `example/adapters.md`.

### Adapters for popular plugins

[`adapters/`](adapters/) is a separate Flutter package with transports for
`flutter_blue_plus` (BLE) and `print_bluetooth_thermal` (Classic on Android),
compiled and analyzed in CI, with unit tests for the logic that does not need
hardware. They are examples to copy or adapt, not dependencies of glyphprint,
and they are not included in the published package. They have not been run
against a real printer.

## Printing from a web app

A browser cannot open a TCP socket. **Glyphprint Bridge**, a small desktop app
for Windows, macOS and Linux, runs on the till computer, takes jobs from your
web app and sends them to the printer. It has a settings window, a tray icon and
can start with the computer.

- [Download](https://github.com/sb-dor/glyphprint/releases) (the newest
  **Glyphprint Bridge** release)
- [Install and set up](https://sb-dor.github.io/glyphprint/bridge-app)
- [Print from your web app](https://sb-dor.github.io/glyphprint/printing-from-the-web)
  with `BridgeTransport`

The releases are pre-releases: the Windows and Linux builds have not yet been
tried on a real computer. The bridge is not part of the pub.dev package; its
code is in [`bridge/`](https://github.com/sb-dor/glyphprint/tree/main/bridge).

## Paper and layouts

`PaperWidth.mm58` is 384 dots / 32 columns, `PaperWidth.mm80` is 576 dots /
48 columns. `StandardLayout` (default), `DetailedLayout` and `SlipLayout` are available;
pass one as `layout:`. `bandRows` (default 128), `feedLines` and `cut` are
also settable.

## Languages and labels

The built-in font has 447 glyphs per weight and covers:

- Russian, Ukrainian, Belarusian, Kazakh, Kyrgyz, Tajik, Uzbek (Cyrillic and
  Latin with `ʻ ʼ`) and Azerbaijani;
- European Latin (Latin-1 and Latin Extended-A, plus Romanian `ș ț`): English,
  Spanish, French, German, Portuguese, Italian, Dutch, Polish, Czech,
  Romanian, Turkish and others;
- currency signs `$ € £ ¥ ₸ ₼ ₽ ₴ ₺`.

Greek (modern, monotonic) is a separate set, so an app that does not need it
does not carry it:

```dart
final printer = GlyphPrinter(
  paper: PaperWidth.mm80,
  regularFont: FallbackFont([BitmapFont.regular, BitmapFont.greekRegular]),
  boldFont: FallbackFont([BitmapFont.bold, BitmapFont.greekBold]),
);
```

Text must be in precomposed form (NFC): combining accents are not composed.
Not covered: Vietnamese, Arabic-script languages and Devanagari (no complex
shaping), Armenian, Georgian.

Captions come from `ReceiptLabels`. Only `ReceiptLabels.ru` is provided; for
another language pass your own strings, as in `example/glyphprint_example.dart`:

```dart
GlyphPrinter(labels: const ReceiptLabels(date: 'Sana:', totalDue: 'TOʻLOV UCHUN:'))
```

## Custom fonts

Pass your own `GlyphFont` as `regularFont` / `boldFont` to `GlyphPrinter`.
The layouts assume a 12-dot grid (32 or 48 columns), so a font with another
cell width is not supported yet.

## Limits

- Two fixed font sizes (regular and bold, plus a scale factor for headings);
  no arbitrary fonts or sizes.
- No complex scripts (see above).
- On 58 mm paper the layouts keep the original column widths (price 6, total 8
  characters). When a number is wider than its column, the item and total
  rows shrink their leading indent so the row stays on one line (adjacent
  columns may then touch, as in `2 x12500 =`). Only a row that does not fit
  in 32 characters even without an indent still wraps, possibly mid-number.
  Adaptive widths are a planned follow-up.
- `DetailedLayout` prints `Сумма` and `СДАЧА:` where the original package
  printed `Сумм` and `СДАЧА`, and ignores the customer, message and status
  fields.
- Not yet tested on real printers; see `doc/PRINTER_TESTING.md`.

## `cancelChineseMode`

Off by default. When on, `FS .` (cancel Chinese mode) is sent after
initialisation. glyphprint sends only raster images, so the printer's text
mode never affects the letters. But some models (the MPT-II / PP583E class)
start in a GB18030 (Chinese double-byte) mode and ignore or misbehave on
commands until it is cancelled; the switch exists for compatibility with
them. Printers that do not know `FS .` may print a stray character for it.
Enable it only if a model needs it.

## Fonts and license

The code is MIT licensed (see `LICENSE`). The
font data is derived from Terminus and is under the SIL Open Font License 1.1
(see `THIRD_PARTY_LICENSES.md`). Because of the Reserved Font Name the shipped
data is called `GlyphprintFont12x24`. The standard Russian letter forms of
`в д и й` (and Tajik `ӣ`) come from Terminus's own alternative variants `dv1`
and `ij1` (Terminus draws the Bulgarian forms by default). The glyphs
`₸ ₼ ₽ ₴ ₺ ẞ`, which Terminus lacks, are drawn by hand.

Design decisions: `doc/DECISIONS.md`.
