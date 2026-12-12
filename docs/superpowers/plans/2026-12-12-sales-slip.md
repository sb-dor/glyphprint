# Sales slip (logo, QR, shop profile) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let glyphprint print a "sales slip" like the photographed receipt: logo, big shop name, tagline, brands line, slip number/date/time/seller, items, totals, payment, two notes, contacts, a QR code, a thank-you line — in any language the bundled font covers.

**Provenance rule (binding):** this feature is written from the photographed receipt and from public standards (ISO/IEC 18004 for QR) only. Nobody working on it may open, fetch, clone or read the `esc_printer` package of `dilovar88/avera-web-flutter` or `sb-dor/avera-web-flutter`, nor any other printing library's source, to copy structure or names. All names below are this project's own. Do not use `gh api`, `git clone`, `curl` against those repositories.

**Architecture:** (1) image rows: an app-supplied decoded image becomes a 1-bit `Bitmap` and is drawn by `RowRenderer` via `PrintRow.image`; text rows get an optional independent height scale; (2) a pure-Dart QR encoder producing a `Bitmap`; (3) new optional `Receipt` fields, a `ShopProfile` model, extra `ReceiptLabels` and a new `SlipLayout`. All raster, dependency-free, web-safe.

**Tech Stack:** Dart only, no runtime dependencies. Dev: `test`, `lints`.

**Spec:** `docs/superpowers/specs/2026-12-11-glyphprint-design.md` (goals unchanged).

## The target (what the photo shows, top to bottom)

```
            [logo image]
          SHOP.NAME            (very large, bold)
 ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО     (bold, centered)
 Mercedes-Benz, Atego, Actros   (bold, centered)
------------------------------
         ТОВАРНЫЙ ЧЕК
Чек № ЧК-20260804-714080
Дата: 04.08.2026
Время: 12:27
Продавец: Сихатфарм Мухаммадсодик
------------------------------
1. SOF PREMIUM памперс раз 4
   1 уп x 135,00      135,00 сом.
------------------------------
Общая сумма:          135,00 сом.
ИТОГО:                135,00 сом.   (bold, double height)
Оплата: наличными
------------------------------
Перед установкой проверьте артикул
------------------------------
Обмен исправного товара возможен в течение 3 дней
------------------------------
WhatsApp: +992 870 555 597
Телефон: +992 870 555 597
Instagram: @taj_truck_
Адрес: Душанбе, ул. Айни, 233
            [QR code]
     Связаться с SHOP.NAME
------------------------------
     СПАСИБО ЗА ПОКУПКУ!       (bold)
------------------------------
```
Empty optional parts are simply not printed (no empty labels, never two separators in a row).

## Global Constraints

- Dart SDK `^3.10.0`; zero runtime dependencies; no Flutter, no `dart:ui`, no `dart:io` in `lib/` outside `tcp_transport_io.dart`; everything compiles to JS.
- All text and images are raster; no printer text mode and no native printer QR command.
- Paper: 58 mm = 384 dots = 32 columns, 80 mm = 576 dots = 48 columns, one column = a 12x24 cell.
- The package never decodes PNG/JPEG: the app passes decoded pixels.
- Existing public behaviour and goldens stay unchanged; every new `Receipt`/`ReceiptItem`/`ReceiptLabels` field is optional with a default.
- Doc comments on public members; tests browser-safe (no `dart:io`, no `@TestOn('vm')`).
- Commits are small and end with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`; never push. Run `dart analyze --fatal-infos` and `dart test` before every commit.

## Review Focus

1. An image wider than the paper is scaled down and never overflows; a zero-size or all-white/transparent image prints nothing and does not throw.
2. QR: empty text, text too long for version 40, and non-ASCII text (UTF-8 bytes) either encode correctly or throw `ArgumentError` with a clear message; the slip skips an invalid link instead of failing. A QR that does not scan is worthless: the encoder is verified with an independent decoder (macOS `CIDetector` via `swift`), not only against itself.
3. Every optional field absent: the slip still prints, no empty labels, no doubled separators.
4. Very long shop names, taglines, notes and addresses wrap (never clip); the big title never exceeds the paper at its scale.
5. All widths computed in runes, never `String.length`.

---

### Task 1: Image rows and independent text height

**Files:** modify `lib/src/raster/bitmap.dart`, `lib/src/print_row.dart`, `lib/src/raster/row_renderer.dart`; tests `test/bitmap_image_test.dart`, `test/row_renderer_image_test.dart`.

**Interfaces — Produces:**
- `Bitmap.fromRgba(int width, int height, Uint8List rgba, {int? maxWidth, int threshold = 128, bool dither = true})` and `Bitmap.fromLuma(int width, int height, Uint8List luma, {int? maxWidth, int threshold = 128, bool dither = true})`. RGBA is 8-bit straight alpha, row-major; transparent pixels count as white (composite over white); luma = 0.299R+0.587G+0.114B; 0 = black = ink. If `maxWidth` < width: area-averaging downscale of the gray values (aspect kept, height rounded, at least 1 row) BEFORE thresholding. Then 1 bit: `dither: true` → Floyd–Steinberg (weights 7/16, 3/16, 5/16, 1/16, left-to-right rows, clamped), else `luma < threshold` = ink. `ArgumentError` for a wrong buffer length, a negative size, or `maxWidth < 1`. A zero width or height gives an empty bitmap of that size.
- `Bitmap scaledToWidth(int width)`: area-averaging downscale of a 1-bit bitmap, a target pixel is ink when ≥ 50% of the source area it covers is ink; if `width >= this.width` returns an equal copy; `ArgumentError` below 1.
- `PrintRow.image(Bitmap bitmap, {RowAlign align = RowAlign.center})` with new field `final Bitmap? image` (null for text/spacer rows).
- `PrintRow(String text, {bool bold, int scale = 1, int? heightScale, RowAlign align})`: glyphs are `scale` times wide and `heightScale ?? scale` times tall; line capacity stays `paper.cols ~/ scale`; row height `cellHeight * (heightScale ?? scale)`; values below 1 count as 1.
- `RowRenderer` draws image rows: wider than `paper.dots` → `scaledToWidth(paper.dots)`; center = `(dots - w) ~/ 2`, left = 0; width-0 or height-0 images add no rows.

- [ ] **Step 1: Failing tests** (`bitmap_image_test.dart`): 2x2 opaque black → all ink; white → none; fully transparent → none; alpha-128 black with `dither:false, threshold:128` → ink; 4x1 ramp `[0,85,170,255]` undithered → `##..`; 64x1 mid-gray dithered keeps 40–60% ink; Floyd–Steinberg on a 2x1 `[100, 100]`… choose a case you compute by hand and assert exact pixels; `maxWidth:2` on a 4x4 checker of 2x2 blocks keeps the blocks; non-integer downscale (3x1 `#.#` → width 2, and 1000x10 with one ink pixel at (999,9) → ink survives in the last column/row of the 576-wide result when coverage allows, assert on a case you compute); wrong length throws; `fromLuma(0,5,Uint8List(0))` ok. (`row_renderer_image_test.dart`): centered 12x4 pattern lands at x=(576-12)~/2, height exactly 4; `left` at x=0; 1000-dot-wide image is scaled to ≤ 576 and keeps its last column when it is ink; width-0 adds no rows; `PrintRow('A', scale:2, heightScale:3)` is 72 dots high, 2x wide, 3x tall (compare with `BitmapFont.regular`), wraps at `cols ~/ 2`.
- [ ] **Step 2: Run** the two files; expect FAIL. **Step 3: Implement.** **Step 4: Run** them, the whole suite (existing goldens unchanged) and `dart test -p chrome` on the new files best-effort.
- [ ] **Step 5: Commit** `feat: image rows and independent text height scale`.

---

### Task 2: QR code encoder

**Files:** create `lib/src/qr/qr_code.dart` (+ `qr_tables.dart`, `qr_reed_solomon.dart`); modify `lib/glyphprint.dart` (export only `QrCode`, `QrEcc`); test `test/qr_code_test.dart`.

**Interfaces — Produces:** `enum QrEcc { low, medium, quartile, high }`; `class QrCode { static QrCode encode(String text, {QrEcc ecc = QrEcc.medium, int? minVersion}); final int version; final int size; final QrEcc ecc; bool module(int x, int y); Bitmap toBitmap({int moduleSize = 4, int quietZone = 4}); }`.
- Byte mode on the UTF-8 bytes (mode 0100; count 8 bits for versions 1–9, 16 bits for 10–40); smallest version 1–40 that fits; terminator and pad bytes 0xEC/0x11; block split and Reed–Solomon (GF(256), 0x11D) and interleaving per ISO/IEC 18004; function patterns, version info for v ≥ 7, format info; zigzag placement; all 8 masks scored with the four penalty rules, best chosen (ties → lowest index).
- Empty text, or text over version 40's capacity → `ArgumentError` stating the byte length and the maximum. `toBitmap`: dark = ink, `moduleSize` dots per module, `quietZone` light modules each side; `moduleSize < 1` or `quietZone < 0` → `ArgumentError`.
- Byte capacities (versions 1/10/40): L 17/271/2953, M 14/213/2331, Q 11/151/1663, H 7/119/1273.

- [ ] **Step 1: Failing tests:** version/size facts (`'https://example.com'` at medium is v2/25; 11 bytes at quartile is v1/21), finder patterns at three corners, timing pattern row/column 6, dark module at (8, 4·version+9), capacity table check for versions 1/10/40 at all levels, `blocks × ecPerBlock + dataCodewords == totalCodewords` for every version and level, boundary: exactly-capacity encodes and capacity+1 at that level moves to the next version (or throws at v40), empty throws, over-capacity throws, deterministic, `toBitmap` width `(size + 2·quiet) · moduleSize`. Tables must be written from your knowledge of ISO/IEC 18004; the identity test catches typos.
- [ ] **Step 2: Run** (FAIL). **Step 3: Implement.** **Independent verification is mandatory:** render codes with `toBitmap` to PNG in a scratch dir OUTSIDE the repo (PBM → PNG with python3 PIL, not `-I`) and decode them with a Swift script using CoreImage `CIDetector(ofType: CIDetectorTypeQRCode)` (`swift script.swift`). Every payload must decode to exactly the input: short strings at every level, a URL at medium, 120 bytes at low, 250 at high, a Cyrillic string, a case with version ≥ 7, a ~400-byte case, each at moduleSize 2, 3, 4, 6 with quietZone 2 and at 8 with quietZone 4; plus a full-capacity sweep of every version at every level. If no independent decoder works, report BLOCKED.
- [ ] **Step 4: Run** the tests, the whole suite, `dart test -p chrome test/qr_code_test.dart`. **Step 5: Commit** `feat: pure-Dart QR code encoder`.

---

### Task 3: Slip fields, shop profile, SlipLayout

**Files:** create `lib/src/model/shop_profile.dart`, `lib/src/layout/slip_layout.dart`; modify `lib/src/model/receipt.dart`, `receipt_item.dart`, `receipt_labels.dart`, `lib/src/layout/layout_helpers.dart` (internal `formatMoney`), `receipt_layout.dart` (`layoutFor`), `lib/glyphprint.dart`; tests `test/slip_layout_test.dart`, `test/slip_models_test.dart`.

**Interfaces:**
- Consumes: Task 1 (`PrintRow.image`, `heightScale`), Task 2 (`QrCode`, `QrEcc`).
- Produces:
  - `class ShopProfile { const ShopProfile({String? name, String? tagline, String? brands, Bitmap? logo, String? topNote, String? bottomNote, String? whatsapp, String? phone, String? instagram, String? address, String? qrLink}); }` (every field optional and documented as "not printed when empty").
  - `Receipt` new optional fields: `slipNumber` (String?), `seller` (String?), `paymentMethod` (String?), `changeGiven` (double?), `owed` (double?), `owedUntil` (DateTime?), `shop` (ShopProfile?); plus `Receipt copyWithShop(ShopProfile shop)` keeping every other field. `ReceiptItem` new optional `sku` (String?, printed as an "Артикул:" line).
  - `ReceiptLabels` new `String` fields with Russian defaults: `slipTitle` 'ТОВАРНЫЙ ЧЕК', `slipNumberLabel` 'Чек №', `timeLabel` 'Время:', `sellerLabel` 'Продавец:', `customerLabel` 'Клиент:', `skuLabel` 'Артикул:', `slipSubtotal` 'Общая сумма:', `slipTotal` 'ИТОГО:', `discountLabel` 'Скидка:', `paymentLabel` 'Оплата:', `changeLabel` 'Сдача:', `owedLabel` 'Долг:', `owedUntilLabel` 'Срок:', `whatsappLabel` 'WhatsApp:', `phoneLabel` 'Телефон:', `instagramLabel` 'Instagram:', `addressLabel` 'Адрес:', `contactWith` 'Связаться с', `thanks` 'СПАСИБО ЗА ПОКУПКУ!'. The existing `date` label and `currency` are reused.
  - `class SlipLayout implements ReceiptLayout` (`const SlipLayout()`) producing, in the order of "The target" above: logo image row (centered) when present; shop name bold centered with `scale = (cols ~/ runeCount)` clamped 1..3 and `heightScale = scale < 2 ? 2 : scale`; tagline and brands bold centered, word-wrapped to `cols`; separator (`'-' * cols`); title bold centered; meta lines (number, date `dd.MM.yyyy`, time `HH:mm`, seller, customer); separator; each item as `N. name`, optional sku line, a row `'   '` + quantity `"qty unit x price"` left and `"lineTotal currency"` right justified within `cols - 3`, a discount line when present, separator; subtotal row justified to `cols`; discount row when any; total row bold with `heightScale: 2`; payment block lines (payment method, change when > 0, owed when > 0 plus its date) then separator; top note, separator, bottom note (wrapped), separator; contact lines (WhatsApp, phone, Instagram, wrapped address); QR image row when `qrLink` is valid (http/https, non-empty host, printable ASCII, no spaces, ≤ 256 chars; `QrCode.encode(link, ecc: medium).toBitmap(moduleSize: largest 2..6 that fits the paper, quietZone: 2)`; skip if none fits) followed by `"${contactWith} ${shop.name}"` centered when the name exists; separator unless last row is one; thanks bold centered; separator. A separator is never printed twice in a row.
  - Money: `formatMoney(double)` → two decimals with a comma (`135,00`), `-0.0` → `0,00`, NaN/Infinity → `ArgumentError`; quantities without trailing zeros. Text values: trim; null, blank, or only dashes (`-`, `–`, `—`) count as absent; control characters become spaces. No field-length caps; long text wraps.
  - `layoutFor('slip')` → `SlipLayout`; `'detailed'` and null/unknown unchanged.
- [ ] **Step 1: Failing tests.** `slip_models_test.dart`: `copyWithShop` keeps every field, new label defaults, `ReceiptItem(sku:)`. `slip_layout_test.dart` (mm80, rows as data): the full receipt of the target (shop name 'АВТО.ЗАПЧАСТИ' = 13 runes → scale 3/heightScale 3; `currency: 'сом.'`; one item `ReceiptItem(id:'1', label:'SOF PREMIUM памперс раз 4', unit:'уп', price:135, qty:1)`; date 2026-08-04 12:27; payment 'наличными'; qrLink 'https://example.com/shop'; logo a 40x10 all-ink bitmap) yields exactly the expected row list (compute justified rows in the test from literals); no shop and no optional fields → only title, meta, items, totals, thanks with no doubled separators; change 5 prints the row, change 0 does not; owed with date prints both; a 60-rune name uses scale 1 and wraps; invalid links ('ftp://x', 'https://a b', a Cyrillic URL, 300 chars) produce no QR row and no "contactWith" row; a valid link gives one image row ≤ 576 (mm80) / ≤ 384 (mm58) dots wide; mm58 justified rows are exactly 32 runes; NaN price throws `ArgumentError`; label override works; `layoutFor('slip')` is a `SlipLayout`; `formatMoney` cases.
- [ ] **Step 2: Run** (FAIL). **Step 3: Implement** (keep `slip_layout.dart` ≲ 450 lines; put helpers in an unexported `slip_helpers.dart` if needed). **Step 4:** new tests, whole suite, analyze, chrome best-effort. **Step 5: Commits** `feat: slip fields and shop profile`, `feat: SlipLayout`.

---

### Task 4: Example, preview, README, decisions

**Files:** modify `example/glyphprint_example.dart`, `tool/preview.dart`, `README.md`, `CHANGELOG.md`, `docs/DECISIONS.md`, `docs/PRINTER_TESTING.md`, `test/example_test.dart`, `test/preview_tool_test.dart`; create `docs/images/slip-ru-80mm.png`, `slip-ru-58mm.png`, `slip-uz-58mm.png`.

- [ ] **Step 1: Failing tests:** `buildSlipExampleBytes()` is non-empty and starts with `1B 40`; the example receipt renders through `GlyphPrinter(layout: const SlipLayout())` on both papers; `tool/preview.dart` gets an extracted `parsePreviewArgs` accepting `--layout standard|slip` (default standard), `--paper 58|80`, `--lang ru|kk|uz`, and rejecting unknown values with a usage error (test valid and invalid values).
- [ ] **Step 2: Run** (FAIL). **Step 3: Implement.** Example: a fictional shop (not a real business), a logo drawn in code with `Bitmap.set`, a `https://example.com/shop` QR, currency `сом.`, plus an Uzbek-Latin label set defined in the example and marked illustrative; a commented snippet showing how an app turns decoded RGBA pixels into a logo with `Bitmap.fromRgba(..., maxWidth: 384)` (decoding itself is the app's job). README: section "Sales slip: logo, QR, shop profile" with usage, the three images, notes (QR drawn by the package, works on any printer; images are decoded pixels; the big title is the 12x24 font scaled so it looks blocky — put the shop name into the logo for a smooth look). CHANGELOG; DECISIONS G-L..G-O (decoded-pixel images, own QR encoder verified independently, separate `slip` layout, `scale` plus `heightScale`), and a note on the provenance rule; PRINTER_TESTING rows for logo density and phone QR scan. Generate the three PNGs with `tool/preview.dart --layout slip` (PBM → PNG with a scratch PIL script outside the repo, 20 px white margin like existing images), look at each, and decode the 80 mm image's QR with the independent decoder.
- [ ] **Step 4: Run** analyze, tests, both preview commands. **Step 5: Commits** `feat: slip example and preview`, `docs: sales slip in README, decisions and previews`.
