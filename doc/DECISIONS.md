# Decisions

Date of all entries: 2026-12-11.

**G-A. Pure Dart over Rust.** The package is plain Dart with no native code
and no runtime dependencies, so it works in Flutter, the Dart VM and (apart
from `TcpTransport`) on the web. Status: accepted.

**G-B. Bitmap font over vector.** A fixed 12x24 bitmap font gives exact dot
alignment and identical output on every platform, with no rasteriser or font
parser. Cost: fixed sizes only (regular, bold, 2x scale). Status: accepted.

**G-C. Raster only.** Every receipt is drawn as an image and sent with
`GS v 0`; there is no code-page text mode in version 1. Code pages are what
breaks the Cyrillic and Central Asian letters on cheap printers. A text fast
path was dropped as not needed. Status: accepted.

**G-D. No transport code, only a port.** `PrinterTransport` is an interface
you implement; `send` must not complete until the bytes have left the device.
`sendInChunks` helps small-buffer links. The optional `TcpTransport` (port
9100, not on web) is the only built-in sender. Bluetooth is left to the
application. Status: accepted.

**G-E. `ReceiptLabels` with only a Russian preset.** All captions are strings
you can replace; only `ReceiptLabels.ru` is provided because other
translations need a native speaker to check. Status: accepted.

**G-F. `cancelChineseMode` defaults to false.** `FS .` can print a stray
character on printers that do not know it. Some models (the MPT-II / PP583E
class) start in a GB18030 mode and ignore or misbehave on commands until it
is cancelled. Because the output is raster-only, the mode never changes how
letters print; the switch exists only for compatibility with such models. The
safer default is off; enable it if a model needs it. Status: accepted.

**G-G. MIT license.** Confirmed by the author on 2026-12-12. The font data
stays under SIL OFL 1.1 (see `THIRD_PARTY_LICENSES.md`), kept out of `LICENSE`
so that pub.dev recognises the MIT text. Status: accepted.

**G-H. Band size 128 rows.** The image is sent as several `GS v 0` commands of
128 rows so a printer with a small receive buffer does not need the whole
image in one command (about 9 KB per band at 80 mm). Configurable through
`bandRows` (1..255). Status: accepted.

**G-I. Standard Russian letter forms from Terminus's alt variants.** Terminus
4.49 draws Bulgarian forms by default (`в` at cap height, `д` like Latin `g`,
`и` like Latin `u`), which read wrong in Russian, Kazakh, Uzbek and Tajik text.
The standard forms are taken from Terminus's own upstream variants `alt/dv1.diff`
(в д) and `alt/ij1.diff` (и й ѝ ӣ ӥ), applied to copies of the BDFs before
generation; the steps are in the header of `tool/generate_font.dart`. No other
variant is applied. `₸ ₼ ₽ ₴` are hand-drawn patches for runes the BDF lacks.
The override mechanism in `tool/glyph_patches.dart` (replace a BDF glyph) is
kept but currently empty. The shipped data is named `GlyphprintFont12x24`, not
Terminus, because of the OFL Reserved Font Name. Status: accepted.

**G-J. 58 mm column widths ported unchanged.** The layouts keep the original
widths (price 6, total 8 characters) on 32 columns. A number wider than its
column no longer wraps the row: item rows (both layouts) and the standard
layout's total rows shrink the leading indent just enough to stay within 32
characters. A row that does not fit even with no indent still wraps,
possibly mid-number. Adaptive widths for 58 mm are a planned follow-up.
Status: known limit (reduced).

**G-K. Dart `^3.10.0`.** Matches the toolchain the package is developed with
and allows records and switch expressions. Status: accepted.

**G-L. Images are decoded pixels, not files.** The package never decodes PNG
or JPEG (that needs a decoder per platform and would add a dependency). The
app passes decoded RGBA or gray pixels to `Bitmap.fromRgba` / `fromLuma`,
which area-average down to the paper width and reduce to one bit (dithered
by default). Status: accepted.

**G-M. Own QR encoder, verified with an independent decoder.** The QR code is
encoded in pure Dart (byte mode, versions 1-40, ISO/IEC 18004) and printed as
an image, so it needs no printer QR command and works on every printer and on
the web. Matching its own tables proves little, so the encoder is checked
against an independent reader, macOS `CIDetector` (via `swift`):

- 331 of 331 codes decoded, each checked for the exact text, the exact
  byte-mode payload, the version and the level. This includes a sweep of
  every version 1-40 at every level, filled to capacity, and all 8 masks at
  several versions.
- 56 of 56 symbols are module-for-module identical to those made by Apple's
  own encoder (`CIQRCodeGenerator`) for the same text, level and mask.
- The QR of every slip preview decodes back to the exact link.

The slip prints the code with a 2-module quiet zone, where ISO/IEC 18004
asks for 4, so that a long link still fits 58 mm paper at a readable module
size. To win back some margin, `SlipLayout` puts an 8-dot blank spacer above
and below the QR row. The blank paper at both sides of the code adds more.
Status: accepted.

**G-N. A separate `slip` layout.** The sales slip is its own `SlipLayout`, not
a mode of `StandardLayout`, so existing output and goldens stay byte-for-byte
unchanged. All new `Receipt`, `ReceiptItem` and `ReceiptLabels` fields are
optional with defaults. Status: accepted.

**G-O. `scale` plus `heightScale`.** A text row keeps its width scale in
`scale` and gets an optional independent `heightScale` (default: same as
`scale`), so the total line can be double height without doubling its width
and the shop name can be as large as fits the paper. Status: accepted.

**G-P. `adapters/` is an unpublished examples package.** `adapters/` is a
separate Flutter package, outside the published archive and the root
analysis, with compile-checked `PrinterTransport` examples for
`flutter_blue_plus` (BLE) and `print_bluetooth_thermal` (Classic on Android).
They are examples to copy, not dependencies of `glyphprint`, which keeps zero
runtime dependencies. The plugin versions are pinned exactly
(`flutter_blue_plus` 2.3.17, `print_bluetooth_thermal` 1.2.5) and the lockfile
is committed so the examples keep compiling; CI analyzes and tests them. The
Classic adapter sends one `writeBytes` call because the Android plugin
prepends a line feed to every call. `flutter_blue_plus` is not BSD: it needs a
paid commercial licence for any for-profit use and may send build-time licence
telemetry, so the adapter makes the app owner pass the `License` explicitly.
Nothing has been run on real hardware yet. Status: accepted.

**G-Q. Letter sets (2026-12-22).** European Latin is part of the bundled font:
it is small (about 35 KB of source per weight in total) and needs no setup.
Greek is a separate pair of constants (`BitmapFont.greekRegular` /
`greekBold`) joined with `FallbackFont`; unused constants are tree-shaken, so
no build flags or extra packages are needed. `₺` and `ẞ` are hand-drawn.
Status: accepted.

**G-R. Printing from the web (2026-12-22).** A local bridge (`bridge/server`)
and a client transport (`bridge/client`), both outside the published package so
glyphprint keeps zero dependencies. The bridge binds 127.0.0.1 only, needs a
token, accepts listed web origins, checks `Host` against DNS rebinding and
prints only to printers named in its config. HTTPS and LAN access are left for
later. Status: accepted.

**Provenance of the slip layout.** The slip layout is written from a
photographed receipt and from public standards (ISO/IEC 18004 for QR). No
other printing library's source was read to copy its structure or names;
all names introduced for the slip are this project's own. The example shop, its contacts and its
logo are made up.
