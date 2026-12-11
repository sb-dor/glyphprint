# glyphprint Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A pure-Dart package that turns a receipt into ESC/POS bytes with all text drawn as a 1-bit bitmap, so Russian and other CIS languages print on any thermal printer; sending the bytes is left to the developer's own transport.

**Architecture:** Layouts turn a `Receipt` into `PrintRow`s (monospace text rows with style). `RowRenderer` draws each row with a 12x24 bitmap font into a `Bitmap`. `EscPos` encodes the bitmap as `GS v 0` raster bands plus init, feed and cut. `GlyphPrinter` ties these together and optionally sends through a tiny `PrinterTransport` port. Nothing in the package knows about Bluetooth.

**Tech Stack:** Dart only, no runtime dependencies. Dev: `test`, `lints`. Font data: Terminus 12x24 (SIL OFL 1.1) subset, generated into Dart.

**Spec:** `docs/superpowers/specs/2026-12-11-glyphprint-design.md`

## Global Constraints

- Package name `glyphprint`; repo `github.com/sb-dor/glyphprint`; Dart SDK `^3.10.0`.
- Zero runtime dependencies. No Flutter, no `dart:ui`, no native code, no build hooks.
- `dart:io` only in `lib/src/transport/tcp_transport_io.dart`, behind a conditional import with a web stub. Everything else compiles to JS.
- No Bluetooth or USB code, no dependency on a Bluetooth package, no discovery.
- Languages for the first version: Russian, Uzbek (Cyrillic and Latin), Kazakh, Tajik, Kyrgyz, Azerbaijani. All text is raster; there is no code-page text mode.
- Paper: 58 mm = 384 dots = 32 columns; 80 mm = 576 dots = 48 columns; one column = a 12x24 cell.
- Reference code lives in `packages/esc_printer` of `sb-dor/avera-web-flutter`; read it with `gh api repos/sb-dor/avera-web-flutter/contents/packages/esc_printer/lib/src/<path> -H 'Accept: application/vnd.github.raw'`. That repo is never cloned into or modified.
- Commits: small and frequent (one per green step group), message ends with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Never push unless the author asks.
- Run `dart analyze --fatal-infos` and `dart test` before every commit.

## Review Focus

Inputs the spec implies but no feature task would test on its own, most likely first:

1. A character the font lacks (emoji, surrogate pair, a letter outside the first language list): prints a visible placeholder box in its column, never throws, never silently disappears. Tabs and zero-width characters do not shift columns; `\n` inside a string starts a new row.
2. Text longer than the paper (item label, store name, customer name, status label), at scale 1 and 2: wraps onto further rows, nothing is clipped or runs off the edge.
3. An empty receipt: no items, empty store name, empty label or unit. Still produces valid bytes that end with the cut command.
4. Non-finite amounts (`NaN`, infinity) throw `ArgumentError` naming the item; `-0.0` prints `0`; a number too wide for the 58 mm column keeps its row aligned (ported `_qtyRow` shrink rule); `previousBalance` set without `currentBalance` does not crash (the original crashes on `!`).
5. The transport fails or `disconnect` fails mid-print: `disconnect` is still attempted and the original error is the one the caller sees. A 300-item receipt (tens of thousands of rows) is cut into bands, each of which fits one `GS v 0` command.

---

### Task 1: Package scaffold and CI

**Files:**
- Create: `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `LICENSE` (MIT, the author's call to change), `README.md` (one paragraph for now), `CHANGELOG.md`, `lib/glyphprint.dart` (empty export list), `.github/workflows/ci.yml`
- Test: `test/smoke_test.dart`

**Interfaces:**
- Produces: a package that resolves with `dart pub get`; `lib/glyphprint.dart` is the only public entry point and every later task adds its exports there.

- [ ] **Step 1: Write the failing test** in `test/smoke_test.dart`: `test('library imports', () { expect(1, 1); })` with `import 'package:glyphprint/glyphprint.dart';`.
- [ ] **Step 2: Run it** with `dart test`. Expected: FAIL (no pubspec).
- [ ] **Step 3: Create the files.** `pubspec.yaml`: name `glyphprint`, `publish_to: none` until the author decides, sdk `^3.10.0`, dev deps `test`, `lints`. `analysis_options.yaml` includes `package:lints/recommended.yaml` with `strict-casts`, `strict-inference`, `strict-raw-types`. CI runs on push and pull request: `dart pub get`, `dart analyze --fatal-infos`, `dart test -p vm`, `dart test -p chrome` (files that use `dart:io` carry `@TestOn('vm')`).
- [ ] **Step 4: Run** `dart analyze --fatal-infos && dart test`. Expected: PASS.
- [ ] **Step 5: Commit** `chore: scaffold glyphprint package`.

---

### Task 2: Value types (paper, rows, receipt, labels)

**Files:**
- Create: `lib/src/paper_width.dart`, `lib/src/print_row.dart`, `lib/src/model/receipt.dart`, `lib/src/model/receipt_item.dart`, `lib/src/model/receipt_labels.dart`
- Modify: `lib/glyphprint.dart` (exports)
- Test: `test/model_test.dart`

**Interfaces:**
- Produces:
  - `enum PaperWidth { mm58, mm80 }` with `int get dots` (384 / 576), `int get cols` (32 / 48), `num get mm`, `static PaperWidth fromMm(int? mm)` (58 → mm58, anything else → mm80, ported behaviour).
  - `enum RowAlign { left, center }`.
  - `class PrintRow { const PrintRow(String text, {bool bold = false, int scale = 1, RowAlign align = RowAlign.left}); const PrintRow.spacer(int dots); final String text; final bool bold; final int scale; final RowAlign align; final int spacerDots; }` (`spacerDots` is 0 for text rows).
  - `Receipt` and `ReceiptItem`: the same fields, constructors and getters as `esc_printer` (`storeName`, `items`, `printedAt`, `customerCode`, `customerName`, `receiptMessage`, `previousBalance`, `currentBalance`, `cash`, `statusLabel`; `subtotal`, `totalDiscount`, `total`, `hasDiscount`, `isEmpty`; item `id`, `label`, `unit`, `price`, `qty`, `discountPct`, `lineSubtotal`, `lineDiscount`, `lineTotal`, `hasDiscount`). Read `lib/src/models/receipt.dart` and `receipt_item.dart` from the reference repo and port them; fix the stale doc comment that mentions `previousDebt` / `currentDebt`.
  - `class ReceiptLabels` with const constructor and these `String` fields, all with Russian defaults taken from `esc_printer` layout B and A: `date` ('Дата:'), `number` ('№'), `name` ('Наименование'), `nameShort` ('Наим'), `qty` ('Кол-во'), `price` ('Цена'), `sum` ('Сумма'), `subtotal` ('ВСЕГО:'), `discountTotal` ('Сумма скидки:'), `discount` ('Скидка'), `totalDue` ('ИТОГО К ОПЛАТЕ:'), `cash` ('НАЛИЧНЫМИ:'), `change` ('СДАЧА:'), `previousBalance` ('Предыдущий баланс:'), `currentBalance` ('Текущий баланс:'), `currency` ('сум.'). `static const ReceiptLabels ru = ReceiptLabels();`. Other languages are made by the developer passing their own strings; no other presets in version 1 (a wrong translation is worse than none).

- [ ] **Step 1: Write failing tests** in `test/model_test.dart`: `PaperWidth.fromMm(58)` is `mm58`, `fromMm(null)` and `fromMm(100)` are `mm80`; `mm58.dots == 384`, `mm80.cols == 48`; a `Receipt` with items (22 x 1 at 5% discount) has `total == 20.9`, `totalDiscount == 1.1` (use `closeTo`), `hasDiscount`; `PrintRow.spacer(8).spacerDots == 8`.
- [ ] **Step 2: Run** `dart test test/model_test.dart`. Expected: FAIL (undefined).
- [ ] **Step 3: Implement** the types above in the listed files and export them.
- [ ] **Step 4: Run** the test again. Expected: PASS.
- [ ] **Step 5: Commit** `feat: paper widths, print rows, receipt models and labels`.

---

### Task 3: Bitmap and ESC/POS raster encoding

**Files:**
- Create: `lib/src/raster/bitmap.dart`, `lib/src/escpos/escpos.dart`
- Modify: `lib/glyphprint.dart`
- Test: `test/bitmap_test.dart`, `test/escpos_test.dart`

**Interfaces:**
- Produces:
  - `class Bitmap { Bitmap(int width, int height); final int width; final int height; bool pixel(int x, int y); void set(int x, int y, {bool on = true}); void blit(Bitmap src, int x, int y); Bitmap scaled(int factor); Bitmap rows(int start, int count); Uint8List toPacked(); String toDebugString({String on = '#', String off = '.'}); }`. Out-of-range `pixel` returns false; out-of-range `set` and `blit` clip silently. `toPacked` is row-major, 1 bit per dot, MSB is the left dot, each row padded to `(width + 7) ~/ 8` bytes, 1 = black.
  - `abstract final class EscPos` with `static final Uint8List initialize` (`1B 40`), `static final Uint8List cancelChineseMode` (`1C 2E`), `static final Uint8List cut` (`1D 56 42 00`), `static Uint8List feed(int lines)` (`1B 64 n`, n clamped to 0..255), `static Uint8List rasterBands(Bitmap bitmap, {int bandRows = 128})`.
  - `rasterBands` emits one command per band: `1D 76 30 00 xL xH yL yH` then the packed rows, where `x = widthBytes` and `y = rows in the band`, both little-endian 16-bit. `bandRows` must be 1..255, otherwise `ArgumentError`. A zero-height bitmap emits nothing.

- [ ] **Step 1: Write failing tests.**
  - Bitmap: a 10x2 bitmap with pixel (0,0) and (9,1) on → `toPacked()` is `[0x80,0x00, 0x00,0x40]`; `toDebugString()` of a 3x2 with (1,0) on is `".#.\n..."`; `scaled(2)` of a 2x1 `[on,off]` is a 4x2 `[on,on,off,off]` twice; `rows(1,1)` copies only that row; `blit` clips at the right edge without throwing.
  - EscPos: a 16x2 bitmap → bytes start `1D 76 30 00 02 00 02 00` and total length 8 + 4; a 16x300 bitmap with `bandRows: 128` → three commands with heights 128, 128, 44 (parse the headers); `bandRows: 0` and `256` throw `ArgumentError`; `feed(300)` ends in `FF`.
- [ ] **Step 2: Run** `dart test test/bitmap_test.dart test/escpos_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `Bitmap` over a `Uint8List` of packed bits (not a `List<bool>`: a 300-item receipt is millions of dots) and `EscPos` as above.
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat: 1-bit bitmap and ESC/POS raster band encoding`.

---

### Task 4: Bitmap font data and loader

**Files:**
- Create: `tool/generate_font.dart`, `tool/glyph_patches.dart`, `lib/src/font/glyph_font.dart`, `lib/src/font/bitmap_font.dart`, `lib/src/font/data/terminus_regular.g.dart`, `lib/src/font/data/terminus_bold.g.dart`, `THIRD_PARTY_LICENSES.md`
- Modify: `lib/glyphprint.dart`
- Test: `test/font_test.dart`

**Interfaces:**
- Consumes: `Bitmap` is not needed here; glyphs are rows of ints.
- Produces:
  - `abstract interface class GlyphFont { int get cellWidth; int get cellHeight; bool supports(int rune); List<int>? glyph(int rune); }`. `glyph` returns `cellHeight` ints, each holding `cellWidth` bits, MSB = left dot, or null when the rune is missing.
  - `class BitmapFont implements GlyphFont { BitmapFont({required int cellWidth, required int cellHeight, required Map<int, List<int>> glyphs}); static final BitmapFont regular; static final BitmapFont bold; }`. `regular` and `bold` are 12x24 and decode their generated data lazily on first use.
  - Generated data format: one base64 string constant per font (`terminusRegularBase64`, `terminusBoldBase64`); the decoded bytes are repeated records of a 4-byte big-endian rune followed by 24 big-endian `uint16` rows (the 12 bits sit in the high 12 bits of the `uint16`).
  - `tool/generate_font.dart --regular <ter-u24n.bdf> --bold <ter-u24b.bdf> --out lib/src/font/data` reads two BDF files and writes the two `.g.dart` files, keeping only the runes in the **required set** (below), then applies `tool/glyph_patches.dart` for any required rune the BDF lacks.
  - `tool/glyph_patches.dart` exposes `const Map<int, List<String>> regularPatches` and `boldPatches`: 24 strings of 12 characters (`#` / `.`) per missing rune, drawn by hand from the base letter plus the diacritic (for example `ғ` = `г` with a short crossbar, `қ` = `к` with a descender, `ң` = `н` with a descender, `ҳ` = `х` with a descender, `ү` = `у`-shaped, `ұ` = `ү` with a bar, `ө` = `о` with a bar, `ә` = Latin `ə`, `һ`, `ӣ`, `ӯ`, `ҷ`; capitals likewise; `ʻ` U+02BB and `ʼ` U+02BC; `₸` U+20B8, `₼` U+20BC).
  - **Required set** (put it in `tool/required_runes.dart` and import it from the generator and the test): ASCII 0x20..0x7E; `Ёё` and the whole of `А`..`я` (U+0410..U+044F); `№` U+2116; `« » “ ” ‘ ’ „ – — … •` and `°`; Uzbek `Ў ў Қ қ Ғ ғ Ҳ ҳ` and `ʻ ʼ`; Kazakh `Ә ә Ғ ғ Қ қ Ң ң Ө ө Ұ ұ Ү ү Һ һ І і`; Tajik `Ӣ ӣ Ӯ ӯ Ҷ ҷ`; Kyrgyz `Ң ң Ө ө Ү ү`; Azerbaijani `Ə ə Ğ ğ İ ı Ş ş Ç ç Ö ö Ü ü`; Ukrainian and Belarusian `Є є Ї ї І і Ў ў Ґ ґ`; currency `₸ ₼ ₽ ₴ €`.

- [ ] **Step 1: Get the font sources.** Terminus 4.49.1 is the font (SIL OFL 1.1, from terminus-font.sourceforge.net); the two files needed are `ter-u24n.bdf` and `ter-u24b.bdf`. **Ask the author before downloading** (state the file names, the source and the size), save them outside the repo (for example `~/Downloads/terminus/`), and tell the author if the license text or the files differ from what is described here. If the download is not approved, stop this task and report it; the rest of the plan does not depend on it until Task 5.
- [ ] **Step 2: Write the failing tests** in `test/font_test.dart`: for every rune in the required set both `BitmapFont.regular.supports(rune)` and `BitmapFont.bold.supports(rune)` are true (the failure message lists the missing runes); every glyph has 24 rows and no row has a bit set above bit 11 when read as `row >> 4` (that is, only the 12 high bits are used); `glyph(0x41)` (`A`) is not all zero; `glyph(0x20)` is all zero; `supports(0x1F600)` (emoji) is false and `glyph(0x1F600)` is null; the regular and the bold `А` differ.
- [ ] **Step 3: Run** `dart test test/font_test.dart`. Expected: FAIL.
- [ ] **Step 4: Implement** `generate_font.dart` (BDF parsing: `ENCODING`, `BBX`, `BITMAP` hex rows; align each glyph inside the 12x24 cell using its `BBX` offsets), the patches, `BitmapFont` and `GlyphFont`; run the generator; commit the generated files. Write `THIRD_PARTY_LICENSES.md` with the Terminus copyright and the OFL text, and say in it which glyphs were hand-drawn patches.
- [ ] **Step 5: Run** the tests. Expected: PASS. Then render `Шалом, Қазақстан! Oʻzbekiston ƏĞŞ ₸ ₼` with a throwaway script that prints `Bitmap.toDebugString()` and look at it; fix patches that look wrong.
- [ ] **Step 6: Commit** `feat: Terminus 12x24 bitmap font with CIS letters`.

---

### Task 5: Row renderer

**Files:**
- Create: `lib/src/raster/row_renderer.dart`
- Modify: `lib/glyphprint.dart`
- Test: `test/row_renderer_test.dart`

**Interfaces:**
- Consumes: `Bitmap`, `GlyphFont`, `BitmapFont`, `PaperWidth`, `PrintRow`, `RowAlign`.
- Produces: `class RowRenderer { RowRenderer({required PaperWidth paper, GlyphFont? regular, GlyphFont? bold}); Bitmap render(List<PrintRow> rows); }` (fonts default to `BitmapFont.regular` / `BitmapFont.bold`). The result is `paper.dots` wide.

Behaviour the tests pin:
- A text row at scale `s` is `cellHeight * s` dots high and each glyph is scaled `s` times in both directions; capacity per row is `paper.cols ~/ s` characters.
- Text longer than the capacity wraps onto further rows at the capacity (a hard wrap, by runes, not by words, so aligned columns survive); `\n` ends the row early.
- Bold rows use the bold font.
- `RowAlign.center` centers the row's text in the paper width in dots (not in whole columns); left starts at x = 0.
- A rune the font lacks draws a hollow box placeholder (cell outline, 2 dots inset) and still takes one cell. `\t` draws as one space. Zero-width runes (U+200B..U+200F, U+FEFF) take no cell. Iteration is by runes, so a surrogate pair counts as one character.
- `PrintRow.spacer(n)` adds n blank dot rows.
- An empty list renders a bitmap with height 0.

- [ ] **Step 1: Write failing tests** (use `toDebugString` on small crops, or compare `pixel` reads against `BitmapFont.regular.glyph`):
  - a row `'A'` at scale 1 puts the `A` glyph at x 0..11, height 24;
  - `'A'` at scale 2 is 48 dots high and the `A` glyph is doubled;
  - a 49-character row on `mm80` becomes two rows (48 + 1), height 48;
  - the same string on `mm58` wraps at 32;
  - a centered `'A'` starts at x `(576 - 12) ~/ 2`;
  - `'😀'` draws the placeholder: same pixels as the placeholder drawn for U+FFFF, and is not blank;
  - `'a​b'` is two cells wide, `'a\tb'` three;
  - `'a\nb'` is two rows;
  - `[PrintRow.spacer(10)]` renders height 10, all blank; `[]` renders height 0.
- [ ] **Step 2: Run** `dart test test/row_renderer_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `RowRenderer.render`: split into laid-out lines first (rune list, wrap, newline), compute the total height, allocate one `Bitmap`, then blit scaled glyph cells.
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat: render print rows with the bitmap font`.

---

### Task 6: Receipt layouts (standard and detailed)

**Files:**
- Create: `lib/src/layout/receipt_layout.dart`, `lib/src/layout/standard_layout.dart`, `lib/src/layout/detailed_layout.dart`, `lib/src/layout/layout_helpers.dart`
- Modify: `lib/glyphprint.dart`
- Test: `test/standard_layout_test.dart`, `test/detailed_layout_test.dart`

**Interfaces:**
- Consumes: `Receipt`, `ReceiptItem`, `ReceiptLabels`, `PaperWidth`, `PrintRow`, `RowAlign`.
- Produces:
  - `abstract interface class ReceiptLayout { List<PrintRow> build(Receipt receipt, PaperWidth paper, ReceiptLabels labels); }`
  - `class StandardLayout implements ReceiptLayout` (`const StandardLayout()`), the port of `TabulatedEscLayoutB`.
  - `class DetailedLayout implements ReceiptLayout` (`const DetailedLayout()`), the port of `TabulatedEscLayoutA`.
  - `ReceiptLayout layoutFor(String? template)`: `'detailed'` → `DetailedLayout`; null, `'standard'` and anything else → `StandardLayout`. The comparison is case-sensitive (port the traps from `receipt_template.dart`, including its doc comment).
  - `layout_helpers.dart` (library-private to `lib/src/layout`): `String formatAmount(double v)`, `String padEnd(String s, int width)`, `String padStart(String s, int width)`, `String qtyRow(String label, String value, int cols, {int minGap = 1})`, `String formatDate(DateTime dt)` (`dd.MM.yy HH:mm`).

Port rules (read both layout files from the reference repo and port the text structure; replace every `buf.addAll(...)` of ESC/POS bytes by `PrintRow`s):
- Every hard-coded Russian string becomes a `ReceiptLabels` field; `сум.` is `labels.currency`.
- Use `receipt.printedAt` for the date (the original used `DateTime.now()` and ignored it).
- Store name: `StandardLayout` prints it bold at scale 2 centered (`RowAlign.center`), on both paper widths (the manual-padding workaround for 58 mm goes away because centering is now in dots). `DetailedLayout` prints it plain, centered.
- Bold on item name rows, `ВСЕГО:` and `ИТОГО К ОПЛАТЕ:` as in the original. Half line feed becomes `PrintRow.spacer(16)`.
- Column geometry, `qtyRow` shrink rule, separator characters (`-` for standard, `.` for detailed) and the two-decimal trimming of `formatAmount` are copied from the original.
- `formatAmount` throws `ArgumentError` for non-finite input, and prints `0` for `-0.0` and for values that round to zero.
- The customer block prints `previousBalance` and `currentBalance` rows independently, each only when present (no `!`).
- Customer and status lines are not truncated by the layout (the renderer wraps them).

- [ ] **Step 1: Write failing tests.** For `StandardLayout` on `mm80` with one item (id `1`, label `Трависил`, unit `шт`, price 22, qty 1), `cash` 30, `printedAt` 2026-04-15 15:13, store `Магазин`:
  - the date row text is `Дата: 15.04.26 15:13`;
  - the header row is `'№  Наименование     ' + '  Кол-во' + '    Цена' + '       Сумма'` (48 characters);
  - the item rows are `'1  Трависил'` (bold) and `' ' * 20 + '     1 x' + '    22 =' + ' ' * 10 + '22'`;
  - the `ИТОГО К ОПЛАТЕ:` row is `' ' * 20 + 'ИТОГО К ОПЛАТЕ:' + ' ' * 11 + '22'`;
  - with `discountPct: 5` the discount row text starts `Скидка -5%(1.1)` and ends `20.9`, and `ВСЕГО:` and `Сумма скидки:` rows appear;
  - every non-wrapping body row has length `paper.cols` or less;
  - the same receipt on `mm58` has all columns re-computed (`nameW` 12, `qtyW` 6, `priceW` 6, `totalW` 8) and a row whose value is too wide for the indent (`formatAmount(123456789)` as the total) still fits on one line without exceeding 32 characters;
  - `previousBalance: 100` with `currentBalance: null` and a customer name does not throw and prints only the previous balance row;
  - `Receipt` with no items, empty store name and no cash produces rows without throwing;
  - an item price of `double.nan` throws `ArgumentError` whose message contains the item label;
  - `labels: ReceiptLabels(totalDue: 'JAMI TO‘LOV:')` replaces the label;
  - `layoutFor('detailed')` is a `DetailedLayout`, `layoutFor('Detailed')`, `layoutFor(null)` and `layoutFor('zzz')` are `StandardLayout`.
  - For `DetailedLayout`: separator rows are `'.' * 48`, the store row is not bold, item row 2 ends in `' сум.'` after the amount, discount and totals labels follow layout A (read the file for the exact strings and add one test per distinct row kind).
- [ ] **Step 2: Run** `dart test test/standard_layout_test.dart test/detailed_layout_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** helpers, then `StandardLayout`, then `DetailedLayout`, committing after each (three small commits).
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat: standard and detailed receipt layouts`.

---

### Task 7: Transport port, exception, chunk helper, TCP

**Files:**
- Create: `lib/src/transport/printer_transport.dart`, `lib/src/transport/printer_transport_exception.dart`, `lib/src/transport/send_in_chunks.dart`, `lib/src/transport/tcp_transport.dart`, `lib/src/transport/tcp_transport_io.dart`, `lib/src/transport/tcp_transport_stub.dart`
- Modify: `lib/glyphprint.dart`
- Test: `test/send_in_chunks_test.dart`, `test/tcp_transport_test.dart` (`@TestOn('vm')`)

**Interfaces:**
- Produces:
  - `abstract interface class PrinterTransport { String get displayName; bool get isConnected; Future<void> connect(); Future<void> send(Uint8List data); Future<void> disconnect(); }`. Port the doc comment of `IPrinterTransport` from the reference repo, in particular the contract that **`send` must not complete until the bytes have actually left the device**, and add the paragraph that raster receipts are much larger than text ones, so a transport with a small buffer or BLE MTU should use `sendInChunks`.
  - `enum PrinterTransportFailure { adapterOff, permissionDenied, notFound, connectionFailed, notAPrinter, unsupportedPlatform, sendFailed, invalidAddress }` and `class PrinterTransportException implements Exception { const PrinterTransportException(this.failure, {this.cause}); final PrinterTransportFailure failure; final Object? cause; }`. Port the docs from the reference file; `invalidAddress` is new and replaces the Russian `Exception` text of the original TCP transport. No localized strings anywhere in the package.
  - `Future<void> sendInChunks(Uint8List data, {required int chunkSize, required Future<void> Function(Uint8List chunk) write, Duration pause = Duration.zero})`: calls `write` with consecutive slices of at most `chunkSize` bytes, awaiting each, waiting `pause` between chunks (not after the last); `chunkSize < 1` throws `ArgumentError`; empty data calls `write` zero times.
  - `class TcpTransport implements PrinterTransport { TcpTransport({required String host, int port = 9100, Duration timeout = const Duration(seconds: 5)}); }`. `connect` throws `PrinterTransportException(invalidAddress)` for an empty host or one outside `^[a-zA-Z0-9.\-_]+$`, `connectionFailed` (with `cause`) when the socket cannot open; `send` connects first if needed, adds the bytes and awaits `flush()`, mapping failures to `sendFailed`; `disconnect` is safe to call twice. `displayName` is `'TCP $host:$port'`. The web stub throws `unsupportedPlatform` from `connect` and `send`.

- [ ] **Step 1: Write failing tests.**
  - `sendInChunks`: 10 bytes with `chunkSize: 4` produces slices of 4, 4, 2 in order; the `write` calls never overlap (record start and end events with delayed writes); `chunkSize: 0` throws `ArgumentError`; empty data makes no calls.
  - `TcpTransport` (vm only): start a `ServerSocket` on `127.0.0.1` port 0, collect what it receives; `connect` + `send([1,2,3])` + `disconnect` delivers exactly `[1,2,3]`; `host: 'bad host!'` throws `invalidAddress`; connecting to a closed port throws `connectionFailed`; `disconnect` twice does not throw; `isConnected` is false before connect, true after, false after disconnect.
- [ ] **Step 2: Run** `dart test test/send_in_chunks_test.dart test/tcp_transport_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the files above; `tcp_transport.dart` is `export 'tcp_transport_stub.dart' if (dart.library.io) 'tcp_transport_io.dart';`.
- [ ] **Step 4: Run** the tests, then `dart test -p chrome test/send_in_chunks_test.dart`. Expected: PASS on both.
- [ ] **Step 5: Commit** `feat: transport port, chunked sending and TCP transport`.

---

### Task 8: GlyphPrinter

**Files:**
- Create: `lib/src/glyph_printer.dart`
- Modify: `lib/glyphprint.dart`
- Test: `test/glyph_printer_test.dart`

**Interfaces:**
- Consumes: everything above.
- Produces:
  ```dart
  class GlyphPrinter {
    GlyphPrinter({
      PaperWidth paper = PaperWidth.mm80,
      ReceiptLayout layout = const StandardLayout(),
      ReceiptLabels labels = ReceiptLabels.ru,
      GlyphFont? regularFont,
      GlyphFont? boldFont,
      int bandRows = 128,
      int feedLines = 4,
      bool cut = true,
      bool cancelChineseMode = false,
    });
    Uint8List render(Receipt receipt);
    Future<void> print(Receipt receipt, {required PrinterTransport via});
  }
  ```
- `render` output order: `EscPos.initialize`, `cancelChineseMode` only if enabled, the raster bands of `RowRenderer.render(layout.build(...))`, `EscPos.feed(feedLines)` when `feedLines > 0`, `EscPos.cut` when `cut`. `cancelChineseMode` defaults to false because an unknown `FS .` can print a stray character on printers that do not use the GB18030 mode (the original needed it for MPT-II and PP583E; the README says so).
- `print` does `connect`, `send(render(receipt))`, then `disconnect` in a `finally`; if `send` or `connect` failed and `disconnect` fails too, the original error is rethrown and the disconnect error is dropped; if only `disconnect` fails, that error is thrown (port of `EscPosReceiptService`).

- [ ] **Step 1: Write failing tests** (a `FakeTransport` that records calls and can be told to fail at `connect`, `send` or `disconnect`):
  - `render` of a small receipt starts with `1B 40`, contains `1D 76 30 00`, and ends with `1D 56 42 00` (cut) preceded by `1B 64 04`; with `cut: false, feedLines: 0` it ends with raster bytes;
  - `cancelChineseMode: true` puts `1C 2E` right after `1B 40`, default does not contain it;
  - the same receipt on `mm58` has a raster width byte pair `30 00` (48 bytes = 384 dots), on `mm80` `48 00`;
  - an empty receipt renders and ends with the cut;
  - a 300-item receipt renders with every `GS v 0` height byte `<= 128`, and total decoded raster rows equal the bitmap height;
  - `print` calls `connect`, `send`, `disconnect` in order and sends exactly `render(receipt)`;
  - when `send` throws `StateError('x')` and `disconnect` also throws, `print` throws the `StateError`; when only `disconnect` throws, that error is thrown;
  - `print` still calls `disconnect` after a failed `connect`;
  - goldens: `test/golden/standard_80.txt` and `standard_58.txt` hold the `Bitmap.toDebugString()` of a fixed receipt (Russian, Uzbek Latin and Kazakh item names), checked in once the author has looked at them (Step 4); the test compares against them.
- [ ] **Step 2: Run** `dart test test/glyph_printer_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `GlyphPrinter`. To compare the golden, expose the bitmap through a `@visibleForTesting`-free route: `GlyphPrinter.renderBitmap(Receipt)` (public, returns the `Bitmap`; `render` calls it), documented as the way to preview a receipt.
- [ ] **Step 4: Run** the tests; write the goldens with `UPDATE_GOLDENS=1 dart test test/glyph_printer_test.dart`, open the files and check the text is readable and not clipped, then run the tests without the variable. Expected: PASS.
- [ ] **Step 5: Commit** `feat: GlyphPrinter renders and prints receipts`.

---

### Task 9: Preview tool, example, README, decisions

**Files:**
- Create: `tool/preview.dart`, `example/glyphprint_example.dart`, `example/adapters.md`, `docs/DECISIONS.md`, `docs/PRINTER_TESTING.md`
- Modify: `README.md`, `CHANGELOG.md`, `pubspec.yaml` (version `0.1.0`)
- Test: `test/example_test.dart`

**Interfaces:**
- Consumes: the public API only (`import 'package:glyphprint/glyphprint.dart'`).
- Produces: documentation and runnable examples; no new API.

- [ ] **Step 1: Write the failing test** `test/example_test.dart`: `import '../example/glyphprint_example.dart'` and call its `Uint8List buildExampleReceiptBytes()`; assert it is non-empty and starts with `1B 40`.
- [ ] **Step 2: Run** `dart test test/example_test.dart`. Expected: FAIL.
- [ ] **Step 3: Write the files.**
  - `example/glyphprint_example.dart`: `buildExampleReceiptBytes()` builds a Russian receipt, a Kazakh one and an Uzbek-Latin one with custom `ReceiptLabels`, plus a `main` that sends the first through `TcpTransport(host: '192.168.1.100')`.
  - `example/adapters.md`: how to wrap three kinds of sender in `PrinterTransport` (a plain `Socket`, `flutter_blue_plus` for BLE with `sendInChunks`, `print_bluetooth_thermal` or similar for Classic): short snippets, each saying which part must wait for the real write. Mark these packages as examples, not dependencies.
  - `tool/preview.dart`: `dart run tool/preview.dart [--paper 58|80] [--out file.pbm]` renders the example receipt and prints the debug string, or writes a `P4` PBM file viewable in any image tool.
  - `README.md`: what it is, why code pages fail (the CIS letters), 20-line quick start, the transport port and contract, paper widths, labels for other languages, custom fonts through `GlyphFont`, limits (no complex scripts, fixed font sizes), `cancelChineseMode`, license of the font.
  - `docs/DECISIONS.md`: numbered decisions G-A.. with date and status: pure Dart over Rust; bitmap font over vector; raster only; no transport code; `ReceiptLabels` with only a Russian preset; `cancelChineseMode` default false; `FS .` rationale; MIT license (provisional); band size 128.
  - `docs/PRINTER_TESTING.md`: a checklist for real printers: 58 and 80 mm, Classic and BLE, one Russian line, one Kazakh/Uzbek line with the special letters, 300-item receipt, density check, what to record (model, connection, result).
- [ ] **Step 4: Run** `dart analyze --fatal-infos && dart test && dart test -p chrome` and `dart run tool/preview.dart`. Expected: PASS and a readable preview.
- [ ] **Step 5: Commit** `docs: README, examples, decisions and printer test checklist`.

---

## Self-Review

- **Spec coverage:** pure Dart, zero deps, web-safe (Tasks 1, 7); languages and font (Task 4); raster printing and bands (Tasks 3, 5, 8); transport-agnostic port with the `send` contract, chunk helper, optional TCP and no discovery (Task 7); ported models and both layouts with their traps (Tasks 2, 6); glyph source interface for custom fonts (Task 4 `GlyphFont`, Task 8 constructor); example adapters in docs, not dependencies (Task 9); open items: font coverage (Task 4), language list (Global Constraints, needs the author's confirmation), real-printer tests (`docs/PRINTER_TESTING.md`, needs hardware).
- **Spec decision recorded here:** raster-only in version 1; the text-mode fast path is dropped as YAGNI.
- **Types:** `PrintRow`, `PaperWidth.dots/cols`, `Bitmap`, `GlyphFont`, `ReceiptLayout.build(receipt, paper, labels)` and `PrinterTransport` are used with the same names and signatures in every task that consumes them.
- **Proportion:** nine tasks, tests carry the exact values, code is limited to signatures.
- **Needs the author:** approval to download the Terminus files (Task 4), the language list, the license, the package publish decision.
