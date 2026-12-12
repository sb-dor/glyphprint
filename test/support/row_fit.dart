import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

/// Expects every text row of [rows] to fit one printed line on [paper]:
/// at most `paper.cols ~/ scale` runes, so the renderer never has to cut a
/// row mid-word.
void expectRowsFit(List<PrintRow> rows, PaperWidth paper, {String? reason}) {
  for (final row in rows) {
    if (row.image != null || row.spacerDots > 0) continue;
    final scale = row.scale < 1 ? 1 : row.scale;
    expect(
      row.text.runes.length,
      lessThanOrEqualTo(paper.cols ~/ scale),
      reason: '${reason ?? paper.name}: "${row.text}" (scale $scale)',
    );
  }
}
