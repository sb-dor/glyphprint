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
character on printers that do not know it, but MPT-II and PP583E style
printers start in GB18030 mode and need it. The safer default is off; turn it
on if Cyrillic prints as Chinese characters. Status: accepted.

**G-G. MIT license.** Provisional; the final choice is the author's. The font
data stays under SIL OFL 1.1 (see `THIRD_PARTY_LICENSES.md`). Status:
provisional.

**G-H. Band size 128 rows.** The image is sent as several `GS v 0` commands of
128 rows so a printer with a small receive buffer does not need the whole
image in one command (about 9 KB per band at 80 mm). Configurable through
`bandRows` (1..255). Status: accepted.

**G-I. Redrawn `в` and the override mechanism.** Terminus draws lowercase `в`
at cap height, which looks wrong in running text. The glyph is redrawn at
x-height by hand through an override in `tool/glyph_patches.dart`, which
`tool/generate_font.dart` applies in place of the BDF glyph. `₸ ₼ ₽ ₴` are
hand-drawn patches for runes the BDF lacks. The shipped data is named `GlyphprintFont12x24`,
not Terminus, because of the OFL Reserved Font Name. Status: accepted.

**G-J. 58 mm column widths ported unchanged.** The layouts keep the original
widths (price 6, total 8 characters) on 32 columns, so long numbers wrap
mid-number. Adaptive widths for 58 mm are a planned follow-up. Status: known
limit.

**G-K. Dart `^3.10.0`.** Matches the toolchain the package is developed with
and allows records and switch expressions. Status: accepted.
