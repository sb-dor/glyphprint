/// The runes every bundled glyphprint font must contain.
///
/// Shared by `tool/generate_font.dart` (which keeps only these runes) and
/// `test/font_test.dart` (which checks that both fonts support all of them).
library;

/// Code points that must be present in the regular and the bold font.
final Set<int> requiredRunes = {
  // Printable ASCII.
  for (var r = 0x20; r <= 0x7E; r++) r,
  // Russian: А..я plus Ё ё.
  for (var r = 0x0410; r <= 0x044F; r++) r,
  ..._runes('Ёё'),
  // Number sign, quotes, dashes, ellipsis, bullet, degree.
  ..._runes('№«»“”‘’„–—…•°'),
  // Uzbek, including the modifier letters U+02BB and U+02BC.
  ..._runes('ЎўҚқҒғҲҳʻʼ'),
  // Kazakh.
  ..._runes('ӘәҒғҚқҢңӨөҰұҮүҺһІі'),
  // Tajik.
  ..._runes('ӢӣӮӯҶҷ'),
  // Kyrgyz.
  ..._runes('ҢңӨөҮү'),
  // Azerbaijani.
  ..._runes('ƏəĞğİıŞşÇçÖöÜü'),
  // Ukrainian and Belarusian.
  ..._runes('ЄєЇїІіЎўҐґ'),
  // Currency: tenge, manat, ruble, hryvnia, euro, lira.
  ..._runes('₸₼₽₴€₺'),
  // European Latin: Latin-1 (Western Europe) and Latin Extended-A (Central
  // Europe, Turkish, Baltic).
  for (var r = 0x00A0; r <= 0x017F; r++) r,
  // Romanian comma-below letters, capital sharp s, single angle quotes, ™.
  ..._runes('ȘșȚțẞ‹›™'),
};

/// Code points of the optional Greek set (modern, monotonic Greek), in both
/// weights. Kept out of [requiredRunes] so apps that do not use it do not
/// carry it.
final Set<int> greekRunes = {
  for (var r = 0x0384; r <= 0x038A; r++) r,
  0x038C,
  for (var r = 0x038E; r <= 0x03A1; r++) r,
  for (var r = 0x03A3; r <= 0x03CE; r++) r,
};

Iterable<int> _runes(String s) => s.runes;
