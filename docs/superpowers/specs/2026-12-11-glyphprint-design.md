# glyphprint: design

Status: draft, waiting for approval. Date: 2026-12-11.

## Intent and why

Thermal receipt printers speak ESC/POS and print text through built-in code
pages. The common Dart packages (`esc_pos_utils` and similar) send text in a code
page, so a language prints only if the printer's code page has its letters.
Russian works through CP866. Uzbek (`ў қ ғ ҳ`), Kazakh (`ә ғ қ ң ө ұ ү һ і`),
Tajik, Kyrgyz, Azerbaijani (`ə`) and others usually do not, and cheap printers
have no font for them.

`glyphprint` draws the text itself as a 1-bit bitmap and sends it as an ESC/POS
raster image, so any language works as long as the font has the letters.

The idea comes from `packages/esc_printer` in `sb-dor/avera-web-flutter` (read
only, never modified): its layouts, models and transport ports are the starting
reference.

## Goals

- Print receipts in Russian and other CIS languages (first list: Russian, Uzbek
  in Cyrillic and Latin, Kazakh, Tajik, Kyrgyz, Azerbaijani) on ESC/POS thermal
  printers, 58 mm and 80 mm.
- Pure Dart, zero dependencies, no Flutter, no native code: works in Flutter,
  server, CLI and web.
- Independent of any transport. The package turns a receipt into bytes; the
  developer sends the bytes through any package (Bluetooth Classic, BLE, TCP,
  USB, a file).

## Non-goals

- No Bluetooth, USB or other plugin code, no dependency on a Bluetooth package.
- No device discovery.
- No ZPL, label or non-ESC/POS printers.
- No complex shaping (Arabic script, Devanagari) in the first version.

## Anti-goals

- A language that prints as `?` or garbage because the code page lacks it.
- Pulling a third-party package into the core, even a convenient one.
- A package that works with the developer's Bluetooth package only.

## Constraints

- Thermal printers print 1 bit per dot (203 dpi: 384 dots at 58 mm, 576 at
  80 mm), so a hand-drawn bitmap font beats a vector font cut down to 1 bit.
- A raster receipt is large (about 43 KB for 600 rows at 80 mm). Cheap printers
  have small buffers and BLE sends in MTU-sized chunks.
- Bitmap font licence and coverage must be checked before it is chosen (see Open
  items).

## Approaches

1. **Pure Dart + bitmap font (chosen).** Glyph tables as Dart constants, text
   drawn into a bitmap, sent with `GS v 0`. No build step, same everywhere.
   Trade-off: fixed sizes (integer scaling), no complex shaping.
2. Pure Dart + vector font (own TTF parser and rasterizer). Any size, but a lot
   of code, and the 1-bit result looks worse at small sizes.
3. Rust core with build hooks (the frustbite model). Fonts and shaping are
   easy, but it brings a toolchain, prebuilt libraries and a CI matrix for a
   job that is a few kilobytes of work. Rejected.

Transport: (A) own Bluetooth through FFI to platform APIs, (B) Flutter plugin,
(C) core plus a separate Bluetooth package, were all rejected in favour of **D:
no transport code at all, only a small port** the developer implements with
whatever package they use.

## Decisions made with the author

- Name `glyphprint`; repo `github.com/sb-dor/glyphprint`.
- Pure Dart, bitmap font, no Rust.
- Transports are the developer's choice; the package only defines the port.

## Shape of the API (a proposal, to refine in the plan)

```dart
final printer = GlyphPrinter(paper: PaperWidth.mm80);
final Uint8List bytes = printer.render(receipt);   // pure, no I/O

// Optional convenience through the port:
await printer.print(receipt, via: myTransport);
```

- `Receipt` and `ReceiptItem` models and the two layouts (A: dots, B: standard)
  are ported from `esc_printer`, keeping their documented traps.
- Port `PrinterTransport`: `connect`, `send`, `disconnect`. The documented
  contract: `send` does not complete until the bytes have really left the device
  (the service disconnects right after it).
- Glyph source interface, so a developer can plug in their own font (vector or
  `dart:ui`) later without changing the API.
- Text mode stays as a fast path when every character is in the printer's code
  page; raster is used for the rest. Whether to keep the fast path in version 1
  is the builder's call (raster only is acceptable).

## Left to the builder

- Splitting the raster into horizontal bands (for example 128 to 256 rows), so a
  small printer buffer does not overflow.
- A `chunks(bytes, size)` helper that transports can use for BLE MTU and pacing.
- Dithering or thresholding, paper-width geometry, cut and feed commands.
- Example adapters (flutter_blue_plus, print_bluetooth_thermal, a plain TCP
  socket) in `example/` and the README, never as dependencies. A tiny `dart:io`
  TCP transport (port 9100) may ship as an optional convenience.

## Open items

- Choose the bitmap font: open licence, 12x24 preferred (matches the printers'
  Font A, so column counts equal text mode), covering the Russian letters, the
  Uzbek, Kazakh, Tajik and Kyrgyz extras and `ə`. Verify coverage before fixing
  it; if one font misses letters, merge glyphs and note the licences.
- Confirm the language list with the author.
- Test on real printers (58 mm and 80 mm, Classic and BLE).
