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
  // Currency: tenge, manat, ruble, hryvnia, euro.
  ..._runes('₸₼₽₴€'),
};

Iterable<int> _runes(String s) => s.runes;
