import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

import '../example/glyphprint_example.dart';
import 'support/row_fit.dart';

void main() {
  test('example receipt renders to ESC/POS bytes starting with init', () {
    final bytes = buildExampleReceiptBytes();
    expect(bytes, isNotEmpty);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
  });

  test('Kazakh and Uzbek examples render too', () {
    for (final lang in ['kk', 'uz']) {
      final bytes = buildExampleReceiptBytes(language: lang);
      expect(bytes.sublist(0, 2), [0x1B, 0x40], reason: lang);
    }
  });

  test('slip example renders to ESC/POS bytes starting with init', () {
    final bytes = buildSlipExampleBytes();
    expect(bytes, isNotEmpty);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
  });

  test('slip example renders on both papers in every language', () {
    for (final paper in PaperWidth.values) {
      for (final lang in ['ru', 'kk', 'uz']) {
        final printer = GlyphPrinter(
          paper: paper,
          layout: const SlipLayout(),
          labels: slipLabels(lang),
        );
        final bitmap = printer.renderBitmap(exampleSlipReceipt(language: lang));
        expect(bitmap.width, paper.dots, reason: '$paper $lang');
        expect(bitmap.height, greaterThan(300), reason: '$paper $lang');
      }
    }
  });

  test('every example slip row fits its paper line', () {
    for (final paper in PaperWidth.values) {
      for (final lang in ['ru', 'kk', 'uz']) {
        final rows = const SlipLayout().build(
          exampleSlipReceipt(language: lang),
          paper,
          slipLabels(lang),
        );
        expectRowsFit(rows, paper, reason: '${paper.name} $lang');
      }
    }
  });

  test('example logo is drawn in code and fits 58 mm', () {
    final logo = exampleLogo();
    expect(logo.width, lessThanOrEqualTo(PaperWidth.mm58.dots));
    expect(logo.height, greaterThan(0));
  });
}
