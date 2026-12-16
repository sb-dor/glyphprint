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
///
/// Anti-widow rule: when the last line is a single word and the line before
/// it has at least 3 words, the previous line's last word moves down to the
/// last line, but only when the two words still fit [width].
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
  _avoidWidow(lines, width);
  return lines;
}

/// Moves the last word of the second-to-last line down to a one-word last
/// line, when that line has at least 3 words and the result fits [width].
void _avoidWidow(List<String> lines, int width) {
  if (lines.length < 2) return;
  final last = lines.last;
  if (last.contains(' ')) return;
  final previous = lines[lines.length - 2];
  final words = previous.split(' ');
  if (words.length < 3) return;
  final moved = words.last;
  if (moved.runes.length + 1 + last.runes.length > width) return;
  lines[lines.length - 2] = words.sublist(0, words.length - 1).join(' ');
  lines[lines.length - 1] = '$moved $last';
}

/// [left] and [right] as rows of at most [width] runes: one justified row
/// when they fit with at least one space between them; otherwise [left]
/// word-wrapped, then [right] right-aligned on its own row (word-wrapped and
/// each line right-aligned when it is longer than [width]).
List<String> justifyRows(String left, String right, int width) {
  final gap = width - left.runes.length - right.runes.length;
  if (gap >= 1) return ['$left${' ' * gap}$right'];
  return [
    ...wordWrap(left, width),
    for (final line in wordWrap(right, width))
      '${' ' * (width - line.runes.length)}$line',
  ];
}

/// [text] word-wrapped with [prefix] before the first line and [indent]
/// spaces before every other line (default: as many as [prefix] has runes).
/// Every line, including the first, is at most [width] runes; the text is
/// wrapped at [width] minus the wider of prefix and indent.
List<String> wrapHanging(String prefix, String text, int width, {int? indent}) {
  final hang = indent ?? prefix.runes.length;
  final widest = hang > prefix.runes.length ? hang : prefix.runes.length;
  final inner = width - widest < 1 ? 1 : width - widest;
  final lines = wordWrap(text, inner);
  if (lines.isEmpty) return [prefix.trimRight()];
  return [
    for (var i = 0; i < lines.length; i++)
      '${i == 0 ? prefix : ' ' * hang}${lines[i]}',
  ];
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
