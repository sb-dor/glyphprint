import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  const layout = DetailedLayout();
  final at = DateTime(2026, 4, 15, 15, 13);

  Receipt receipt({
    double price = 22,
    double? discountPct,
    String unit = 'шт',
    double? cash = 30,
    List<ReceiptItem>? items,
  }) => Receipt(
    storeName: 'Магазин',
    printedAt: at,
    cash: cash,
    items:
        items ??
        [
          ReceiptItem(
            id: '1',
            label: 'Трависил',
            unit: unit,
            price: price,
            qty: 1,
            discountPct: discountPct,
          ),
        ],
  );

  List<PrintRow> build(
    Receipt r, [
    PaperWidth paper = PaperWidth.mm80,
    ReceiptLabels labels = ReceiptLabels.ru,
  ]) => layout.build(r, paper, labels);

  List<String> texts(List<PrintRow> rows) => [for (final r in rows) r.text];

  String padRow(String left, String right, int cols) =>
      left + ' ' * (cols - left.length - right.length) + right;

  final dots = '.' * 48;

  test('row sequence on 80 mm', () {
    expect(texts(build(receipt())), [
      'Магазин',
      '15.04.26 15:13',
      '№  Наименование       Кол-во    Цена       Сумма',
      dots,
      '1  Трависил',
      '${' ' * 20} 1 шт. x    22 =     22 сум.',
      dots,
      padRow('ВСЕГО:', '22', 48),
      dots,
      padRow('ИТОГО К ОПЛАТЕ:', '22', 48),
      padRow('НАЛИЧНЫМИ:', '30', 48),
      padRow('СДАЧА:', '8', 48),
    ]);
  });

  test('store row is plain and centered', () {
    final store = build(receipt()).first;
    expect(store.bold, isFalse);
    expect(store.scale, 1);
    expect(store.align, RowAlign.center);
  });

  test('date row has no prefix', () {
    expect(build(receipt())[1].text, '15.04.26 15:13');
  });

  test('separator rows are dots', () {
    final t = texts(build(receipt()));
    expect(t.where((s) => s == dots).length, 3);
    expect(t.any((s) => s.startsWith('---')), isFalse);
  });

  test('header always uses the long name label, truncated on 58 mm', () {
    expect(
      build(receipt(), PaperWidth.mm58)[2].text,
      '№  НаименоваКол-во  Цена   Сумма',
    );
  });

  test('item name row is not bold', () {
    final row = build(receipt())[4];
    expect(row.text, '1  Трависил');
    expect(row.bold, isFalse);
  });

  test('item row 2 has the unit and ends in the currency', () {
    final row = build(receipt())[5].text;
    expect(row, endsWith('22 сум.'));
    expect(row, contains('1 шт. x'));
    expect(row.length, 48);
  });

  test('item row 2 without a unit', () {
    expect(
      build(receipt(unit: ''))[5].text,
      '${' ' * 20}     1 x    22 =     22 сум.',
    );
  });

  test('ВСЕГО row is bold and always printed', () {
    final row = build(receipt()).firstWhere((r) => r.text.startsWith('ВСЕГО:'));
    expect(row.bold, isTrue);
  });

  test('discount row: percent of subtotal and negative amount', () {
    final t = texts(build(receipt(discountPct: 5)));
    expect(t, contains(padRow('Скидка 5%:', '-1.1', 48)));
    expect(t.any((s) => s.startsWith('Скидка -')), isFalse);
    expect(t, contains(padRow('ИТОГО К ОПЛАТЕ:', '20.9', 48)));
  });

  test('no discount row without a discount', () {
    expect(texts(build(receipt())).any((s) => s.startsWith('Скидка')), isFalse);
  });

  test('ИТОГО К ОПЛАТЕ row is bold', () {
    final row = build(
      receipt(),
    ).firstWhere((r) => r.text.startsWith('ИТОГО К ОПЛАТЕ:'));
    expect(row.bold, isTrue);
  });

  test('cash and change rows use receipt.cash', () {
    final t = texts(build(receipt(cash: 100)));
    expect(t, contains(padRow('НАЛИЧНЫМИ:', '100', 48)));
    expect(t.last, padRow('СДАЧА:', '78', 48));
  });

  test('without cash the cash row repeats the total and change is 0', () {
    final t = texts(build(receipt(cash: null)));
    expect(t, contains(padRow('НАЛИЧНЫМИ:', '22', 48)));
    expect(t.last, padRow('СДАЧА:', '0', 48));
  });

  test('non-finite cash throws naming the field', () {
    expect(
      () => build(receipt(cash: double.nan)),
      throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'cash')),
    );
  });

  test('two items each get a dots separator', () {
    final r = receipt(
      items: const [
        ReceiptItem(
          id: 'a',
          label: 'Evy baby 4',
          unit: 'уп',
          price: 135,
          qty: 1,
        ),
        ReceiptItem(id: 'b', label: 'Дафтар', unit: '', price: 22, qty: 1),
      ],
    );
    final t = texts(build(r));
    expect(t.sublist(4, 10), [
      '1  Evy baby 4',
      '${' ' * 20} 1 уп. x   135 =    135 сум.',
      dots,
      '2  Дафтар',
      '${' ' * 20}     1 x    22 =     22 сум.',
      dots,
    ]);
  });

  test('58 mm: item row 2 with a unit shrinks the indent', () {
    final r = Receipt(
      storeName: 'Магазин',
      printedAt: at,
      items: const [
        ReceiptItem(id: '1', label: 'Сыр', unit: 'шт', price: 12500, qty: 3),
      ],
    );
    final row = texts(build(r, PaperWidth.mm58))[5];
    expect(row.length, lessThanOrEqualTo(32), reason: row);
    expect(row, contains('37500 сум.'));
    expect(row, '${' ' * 8}3 шт. x12500 =37500 сум.');
  });

  test('receiptMessage is not printed', () {
    final r = Receipt(
      storeName: 'Магазин',
      printedAt: at,
      receiptMessage: 'Спасибо за покупку!',
      items: const [],
    );
    expect(texts(build(r)).any((s) => s.contains('Спасибо')), isFalse);
  });

  test('a padRow overflow keeps a single space', () {
    final label = 'X' * 31;
    final t = texts(
      build(receipt(), PaperWidth.mm58, ReceiptLabels(totalDue: label)),
    );
    expect(t, contains('$label 22'));
  });

  test('a padRow that fits exactly is cols characters', () {
    final label = 'X' * 30;
    final t = texts(
      build(receipt(), PaperWidth.mm58, ReceiptLabels(totalDue: label)),
    );
    expect(t, contains('${label}22'));
    expect(t.where((s) => s.startsWith(label)).single.length, 32);
  });

  test('custom labels and currency', () {
    final t = texts(
      build(
        receipt(),
        PaperWidth.mm80,
        const ReceiptLabels(currency: 'so‘m', totalDue: 'JAMI:'),
      ),
    );
    expect(t[5], endsWith('22 so‘m'));
    expect(t, contains(padRow('JAMI:', '22', 48)));
  });

  test('empty receipt builds', () {
    final r = Receipt(storeName: '', items: const [], printedAt: at);
    for (final paper in PaperWidth.values) {
      expect(
        texts(build(r, paper)),
        contains(padRow('ВСЕГО:', '0', paper.cols)),
      );
    }
  });

  test('non-finite item amount throws with the item label', () {
    expect(
      () => build(receipt(price: double.nan)),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('Трависил'),
        ),
      ),
    );
  });

  // On 58 mm, layout A's item row 2 can exceed 32 characters (the qty and
  // amount cells are not truncated); the renderer wraps it.
  test('body rows fit 80 mm paper', () {
    for (final paper in [PaperWidth.mm80]) {
      for (final r in build(receipt(discountPct: 5), paper)) {
        expect(r.text.length, lessThanOrEqualTo(paper.cols), reason: r.text);
      }
    }
  });
}
