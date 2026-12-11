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

**G-G. MIT license.** Provisional; the final choice is the author's. The font
data stays under SIL OFL 1.1 (see `THIRD_PARTY_LICENSES.md`). Status:
provisional.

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
