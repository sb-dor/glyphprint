/// Text helpers for `SlipLayout`. Library-private to `lib/src/layout`; not
/// exported from the package. Every width here is counted in runes.
library;

import 'layout_helpers.dart';

/// Longest link that is encoded as a QR code.
const int maxQrLinkLength = 256;

/// [value] made printable: control characters become spaces, then the
/// result is trimmed. Returns null when [value] is null, blank, or made
/// only of dashes (`-`, `–`, `—`) and spaces, so the caller prints nothing.
String? cleanText(String? value) {
  if (value == null) return null;
  final cleaned = String.fromCharCodes([
    for (final r in value.runes) _isControl(r) ? 0x20 : r,
  ]).trim();
  final meaningful = cleaned.runes.any(
    (r) => r != 0x20 && r != 0x2D && r != 0x2013 && r != 0x2014,
  );
  return meaningful ? cleaned : null;
}

bool _isControl(int r) => r < 0x20 || (r >= 0x7F && r <= 0x9F);

/// Splits [text] into lines of at most [width] runes, breaking at spaces.
/// A word longer than [width] is split into [width]-rune pieces (never
/// clipped). Runs of spaces collapse to one.
List<String> wordWrap(String text, int width) {
  final lines = <String>[];
  var line = <int>[];
  for (final word in text.split(' ')) {
    var runes = word.runes.toList();
    if (runes.isEmpty) continue;
    if (line.isNotEmpty && line.length + 1 + runes.length <= width) {
      line
        ..add(0x20)
        ..addAll(runes);
      continue;
    }
    if (line.isNotEmpty) lines.add(String.fromCharCodes(line));
    while (runes.length > width) {
      lines.add(String.fromCharCodes(runes.sublist(0, width)));
      runes = runes.sublist(width);
    }
    line = runes;
  }
  if (line.isNotEmpty) lines.add(String.fromCharCodes(line));
  return lines;
}

/// [left] and [right] with spaces between them to fill [width] runes; when
/// they do not fit, one space between them and the renderer wraps the row.
String justify(String left, String right, int width) {
  final gap = width - left.runes.length - right.runes.length;
  return gap < 1 ? '$left $right' : '$left${' ' * gap}$right';
}

/// [v] as a quantity: no trailing zeros, decimal comma (`1,5`).
String formatQty(double v) => formatAmount(v).replaceFirst('.', ',');

/// Formats [dt] as `dd.MM.yyyy`.
String formatDay(DateTime dt) =>
    '${_two(dt.day)}.${_two(dt.month)}.${dt.year.toString().padLeft(4, '0')}';

/// Formats [dt] as `HH:mm`.
String formatTime(DateTime dt) => '${_two(dt.hour)}:${_two(dt.minute)}';

String _two(int n) => n.toString().padLeft(2, '0');

/// Whether [link] may be printed as a QR code: an http or https URL with a
/// host, at most [maxQrLinkLength] characters, made only of printable ASCII
/// without spaces.
bool isValidQrLink(String link) {
  if (link.isEmpty || link.length > maxQrLinkLength) return false;
  for (final c in link.codeUnits) {
    if (c <= 0x20 || c > 0x7E) return false;
  }
  final uri = Uri.tryParse(link);
  if (uri == null) return false;
  final scheme = uri.scheme.toLowerCase();
  return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
}
