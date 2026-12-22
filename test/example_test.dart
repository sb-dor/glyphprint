import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

import '../example/glyphprint_example.dart';
import 'support/row_fit.dart';

/// [r] with one marked-up and one returned marked-up item added, so the
/// markup captions are rendered too.
Receipt withMarkups(Receipt r) => Receipt(
  storeName: r.storeName,
  printedAt: r.printedAt,
  slipNumber: r.slipNumber,
  seller: r.seller,
  paymentMethod: r.paymentMethod,
  shop: r.shop,
  items: [
    ...r.items,
    const ReceiptItem(
      id: 'm1',
      label: 'Срочная доставка',
      unit: 'шт',
      price: 12345678,
      qty: 12,
      discountPct: -15,
    ),
    const ReceiptItem(
      id: 'm2',
      label: 'Возврат срочной доставки',
      unit: 'шт',
      price: 1500,
      qty: -1,
      discountPct: -15,
    ),
  ],
);

void main() {
  test('example receipt renders to ESC/POS bytes starting with init', () {
    final bytes = buildExampleReceiptBytes();
    expect(bytes, isNotEmpty);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
  });

  test('Kazakh, Uzbek and Tajik examples render too', () {
    for (final lang in ['kk', 'uz', 'tg']) {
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
      for (final lang in ['ru', 'kk', 'uz', 'tg']) {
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
      for (final lang in ['ru', 'kk', 'uz', 'tg']) {
        final rows = const SlipLayout().build(
          withMarkups(exampleSlipReceipt(language: lang)),
          paper,
          slipLabels(lang),
        );
        expectRowsFit(rows, paper, reason: '${paper.name} $lang');
      }
    }
  });

  test('every example slip prints its own markup caption', () {
    const captions = {
      'ru': 'Наценка:',
      'kk': 'Үстеме:',
      'uz': 'Ustama:',
      'tg': 'Иловапулӣ:',
    };
    captions.forEach((lang, caption) {
      final rows = const SlipLayout().build(
        withMarkups(exampleSlipReceipt(language: lang)),
        PaperWidth.mm80,
        slipLabels(lang),
      );
      final text = rows.map((r) => r.text).toList();
      // One row per marked-up item plus the totals row.
      expect(
        text.where((t) => t.contains(caption)),
        hasLength(3),
        reason: lang,
      );
    });
  });

  test('Kazakh slips use Kazakh slip captions, not the Russian defaults', () {
    expect(slipLabels('kk'), same(kazakhSlipLabels));
    final rows = const SlipLayout().build(
      exampleSlipReceipt(language: 'kk'),
      PaperWidth.mm80,
      slipLabels('kk'),
    );
    final text = rows.map((r) => r.text).join('\n');
    expect(text, contains('САТУ ЧЕГІ'));
    expect(text, contains('САТЫП АЛҒАНЫҢЫЗҒА РАХМЕТ!'));
    for (final ru in ['ТОВАРНЫЙ ЧЕК', 'Продавец:', 'ИТОГО:', 'СПАСИБО']) {
      expect(text, isNot(contains(ru)), reason: ru);
    }
  });

  test('Tajik receipts use Tajik captions, not the Russian defaults', () {
    expect(slipLabels('tg'), same(tajikSlipLabels));
    final rows = const SlipLayout().build(
      exampleSlipReceipt(language: 'tg'),
      PaperWidth.mm80,
      slipLabels('tg'),
    );
    final text = rows.map((r) => r.text).join('\n');
    expect(text, contains('ЧЕКИ МОЛ'));
    expect(text, contains('ТАШАККУР БАРОИ ХАРИД!'));
    for (final ru in ['ТОВАРНЫЙ ЧЕК', 'Продавец:', 'ИТОГО:', 'СПАСИБО']) {
      expect(text, isNot(contains(ru)), reason: ru);
    }
    expect(exampleReceipt(language: 'tg').storeName, 'Мағозаи «Наврӯз»');
  });

  test('every example slip rune is in the bundled fonts', () {
    for (final lang in ['ru', 'kk', 'uz', 'tg']) {
      final rows = const SlipLayout().build(
        withMarkups(exampleSlipReceipt(language: lang)),
        PaperWidth.mm80,
        slipLabels(lang),
      );
      for (final row in rows) {
        final font = row.bold ? BitmapFont.bold : BitmapFont.regular;
        for (final r in row.text.runes) {
          if (r == 0xA0) continue; // drawn as a space
          expect(
            font.supports(r),
            isTrue,
            reason: '$lang U+${r.toRadixString(16)}',
          );
        }
      }
    }
  });

  test('example logo is drawn in code and fits 58 mm', () {
    final logo = exampleLogo();
    expect(logo.width, lessThanOrEqualTo(PaperWidth.mm58.dots));
    expect(logo.height, greaterThan(0));
  });
}
