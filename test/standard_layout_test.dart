import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint/src/layout/layout_helpers.dart';
import 'package:test/test.dart';

void main() {
  group('formatAmount', () {
    test('drops trailing zeros', () {
      expect(formatAmount(22), '22');
      expect(formatAmount(20.9), '20.9');
      expect(formatAmount(1.1), '1.1');
      expect(formatAmount(1.25), '1.25');
      expect(formatAmount(1.999), '2');
      expect(formatAmount(-1.5), '-1.5');
      expect(formatAmount(123456789), '123456789');
    });

    test('prints 0 for -0.0 and values that round to zero', () {
      expect(formatAmount(-0.0), '0');
      expect(formatAmount(0), '0');
      expect(formatAmount(-0.001), '0');
      expect(formatAmount(0.004), '0');
    });

    test('throws ArgumentError for non-finite input', () {
      expect(() => formatAmount(double.nan), throwsArgumentError);
      expect(() => formatAmount(double.infinity), throwsArgumentError);
      expect(() => formatAmount(double.negativeInfinity), throwsArgumentError);
    });
  });

  group('padEnd / padStart', () {
    test('padEnd left-aligns and truncates', () {
      expect(padEnd('ab', 4), 'ab  ');
      expect(padEnd('abcdef', 4), 'abcd');
    });

    test('padStart right-aligns and does not truncate', () {
      expect(padStart('ab', 4), '  ab');
      expect(padStart('abcdef', 4), 'abcdef');
    });
  });

  group('qtyRow', () {
    test('indents to the qty column on 80 mm', () {
      expect(
        qtyRow('ИТОГО К ОПЛАТЕ:', '22', 48),
        '${' ' * 20}ИТОГО К ОПЛАТЕ:${' ' * 11}22',
      );
    });

    test('shrinks the indent when the value is too wide for 58 mm', () {
      final row = qtyRow('ИТОГО К ОПЛАТЕ:', '123456789', 32);
      expect(row.length, 32);
      expect(row, '${' ' * 7}ИТОГО К ОПЛАТЕ: 123456789');
    });

    test('falls back to label, minGap spaces and value', () {
      final label = 'x' * 30;
      expect(qtyRow(label, '123', 32, minGap: 2), '$label  123');
    });
  });

  test('column widths for 80 mm and 58 mm', () {
    expect(
      [nameWidth(48), qtyWidth(48), priceWidth(48), totalWidth(48)],
      [20, 8, 8, 12],
    );
    expect(
      [nameWidth(32), qtyWidth(32), priceWidth(32), totalWidth(32)],
      [12, 6, 6, 8],
    );
  });

  test('formatDate is dd.MM.yy HH:mm', () {
    expect(formatDate(DateTime(2026, 4, 15, 15, 13)), '15.04.26 15:13');
    expect(formatDate(DateTime(2005, 1, 2, 3, 4)), '02.01.05 03:04');
  });

  group('StandardLayout', () {
    const layout = StandardLayout();
    final at = DateTime(2026, 4, 15, 15, 13);

    Receipt receipt({
      double price = 22,
      double qty = 1,
      double? discountPct,
      double? cash = 30,
      String store = 'Магазин',
      String? customerCode,
      String? customerName,
      double? previousBalance,
      double? currentBalance,
      String? statusLabel,
      String? receiptMessage,
    }) => Receipt(
      storeName: store,
      printedAt: at,
      cash: cash,
      customerCode: customerCode,
      customerName: customerName,
      previousBalance: previousBalance,
      currentBalance: currentBalance,
      statusLabel: statusLabel,
      receiptMessage: receiptMessage,
      items: [
        ReceiptItem(
          id: '1',
          label: 'Трависил',
          unit: 'шт',
          price: price,
          qty: qty,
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

    PrintRow rowContaining(List<PrintRow> rows, String s) =>
        rows.firstWhere((r) => r.text.contains(s));

    test('row sequence on 80 mm', () {
      final rows = build(receipt());
      final dashes = '-' * 48;
      expect(texts(rows), [
        '',
        'Магазин',
        '',
        'Дата: 15.04.26 15:13',
        '№  Наименование       Кол-во    Цена       Сумма',
        dashes,
        '1  Трависил',
        '${' ' * 20}     1 x    22 =${' ' * 10}22',
        dashes,
        '${' ' * 20}ИТОГО К ОПЛАТЕ:${' ' * 11}22',
        qtyRow('НАЛИЧНЫМИ:', '30', 48),
        qtyRow('СДАЧА:', '8', 48),
        '',
      ]);
      expect(rows.first.spacerDots, 16);
      expect(rows[2].spacerDots, 16);
      expect(rows.last.spacerDots, 16);
    });

    test('store name is bold, scale 2, centered', () {
      final store = build(receipt())[1];
      expect(store.bold, isTrue);
      expect(store.scale, 2);
      expect(store.align, RowAlign.center);
      final store58 = build(receipt(), PaperWidth.mm58)[1];
      expect(store58.text, 'Магазин');
      expect(store58.scale, 2);
      expect(store58.align, RowAlign.center);
    });

    test('date row uses printedAt', () {
      expect(build(receipt())[3].text, 'Дата: 15.04.26 15:13');
    });

    test('header row is 48 characters', () {
      final header = build(receipt())[4].text;
      expect(
        header,
        '№  Наименование     '
        '  Кол-во'
        '    Цена'
        '       Сумма',
      );
      expect(header.length, 48);
    });

    test('item rows', () {
      final rows = build(receipt());
      expect(rows[6].text, '1  Трависил');
      expect(rows[6].bold, isTrue);
      expect(rows[7].text, '${' ' * 20}     1 x    22 =${' ' * 10}22');
      expect(rows[7].bold, isFalse);
    });

    test('total due row is bold and indented', () {
      final row = rowContaining(build(receipt()), 'ИТОГО К ОПЛАТЕ:');
      expect(row.text, '${' ' * 20}ИТОГО К ОПЛАТЕ:${' ' * 11}22');
      expect(row.bold, isTrue);
    });

    test('discount rows', () {
      final rows = build(receipt(discountPct: 5));
      final disc = rowContaining(rows, 'Скидка -');
      expect(disc.text.trimLeft(), startsWith('Скидка -5%(1.1)'));
      expect(disc.text, endsWith('20.9'));
      expect(disc.text, qtyRow('Скидка -5%(1.1)', '20.9', 48));
      final subtotal = rowContaining(rows, 'ВСЕГО:');
      expect(subtotal.text, qtyRow('ВСЕГО:', '22', 48));
      expect(subtotal.bold, isTrue);
      expect(
        rowContaining(rows, 'Сумма скидки:').text,
        qtyRow('Сумма скидки:', '1.1', 48),
      );
      expect(rowContaining(rows, 'ИТОГО').text, endsWith('20.9'));
    });

    test('no ВСЕГО or discount rows without a discount', () {
      final t = texts(build(receipt()));
      expect(t.any((s) => s.contains('ВСЕГО:')), isFalse);
      expect(t.any((s) => s.contains('Сумма скидки')), isFalse);
    });

    test('non-wrapping body rows fit the paper', () {
      for (final paper in PaperWidth.values) {
        final rows = build(
          receipt(
            discountPct: 5,
            customerCode: '1',
            customerName: 'M',
            previousBalance: 1,
            currentBalance: 2,
            statusLabel: 'OK',
          ),
          paper,
        );
        for (final r in rows) {
          if (r.scale != 1 || r.text.startsWith('1  ')) continue;
          expect(r.text.length, lessThanOrEqualTo(paper.cols), reason: r.text);
        }
      }
    });

    test('58 mm recomputes columns', () {
      final rows = build(receipt(), PaperWidth.mm58);
      expect(rows[4].text, '№  Наим     Кол-во  Цена   Сумма');
      expect(rows[5].text, '-' * 32);
      expect(rows[7].text, '${' ' * 12}   1 x  22 =${' ' * 6}22');
      expect(
        rowContaining(rows, 'ИТОГО').text,
        '${' ' * 12}ИТОГО К ОПЛАТЕ:   22',
      );
    });

    test('58 mm: a value too wide for the indent stays on one line', () {
      final rows = build(
        receipt(price: 123456789, cash: null),
        PaperWidth.mm58,
      );
      final total = rowContaining(rows, 'ИТОГО').text;
      expect(total, endsWith(formatAmount(123456789)));
      expect(total.length, lessThanOrEqualTo(32));
      expect(total.trimLeft(), 'ИТОГО К ОПЛАТЕ: 123456789');
    });

    test('58 mm: item amounts row shrinks the indent, total intact', () {
      final rows = build(receipt(price: 12500, qty: 3), PaperWidth.mm58);
      final amounts = rows[7].text;
      expect(amounts.length, lessThanOrEqualTo(32), reason: amounts);
      expect(amounts, endsWith(' 37500'));
      expect(amounts, '${' ' * 11}   3 x12500 =   37500');
      for (final r in rows) {
        if (r.scale != 1 || r.text.startsWith('1  ')) continue;
        expect(r.text.length, lessThanOrEqualTo(32), reason: r.text);
      }
    });

    test('itemAmountsRow keeps the full indent when nothing fits', () {
      final total = '9' * 30;
      expect(
        itemAmountsRow('1 x', '2 =', total, 32),
        '${' ' * 12}   1 x   2 =$total',
      );
    });

    test('previousBalance without currentBalance', () {
      late List<PrintRow> rows;
      expect(
        () =>
            rows = build(receipt(customerName: 'Mansur', previousBalance: 100)),
        returnsNormally,
      );
      final t = texts(rows);
      expect(t, contains(qtyRow('Предыдущий баланс:', '100', 48)));
      expect(t.any((s) => s.contains('Текущий баланс')), isFalse);
    });

    test('customer block', () {
      final rows = build(
        receipt(
          customerCode: '123456987',
          customerName: 'Mansur',
          previousBalance: 170,
          currentBalance: 162,
        ),
      );
      final t = texts(rows);
      final i = t.indexOf('123456987 | Mansur');
      expect(i, greaterThan(0));
      expect(rows[i].bold, isTrue);
      expect(t[i - 1], '-' * 48);
      expect(t[i + 1], qtyRow('Предыдущий баланс:', '170', 48));
      expect(t[i + 2], qtyRow('Текущий баланс:', '162', 48));
    });

    test('customer name alone, and long names are not truncated', () {
      final long = 'Ф' * 60;
      final t = texts(build(receipt(customerName: long)));
      expect(t, contains(long));
      expect(texts(build(receipt(customerCode: '42'))), contains('42'));
    });

    test('status label is bold, centered, not truncated', () {
      final label = 'Н' * 60;
      final rows = build(receipt(statusLabel: label));
      final status = rows.firstWhere((r) => r.text == label);
      expect(status.bold, isTrue);
      expect(status.align, RowAlign.center);
      expect(rows[rows.indexOf(status) - 1].text, '-' * 48);
    });

    test('receipt message: plain, centered, after customer, before status', () {
      final rows = build(
        receipt(
          customerName: 'Mansur',
          receiptMessage: 'Спасибо за покупку!',
          statusLabel: 'НЕ ПОДТВЕРЖДЕНО',
        ),
      );
      final t = texts(rows);
      final m = t.indexOf('Спасибо за покупку!');
      expect(m, greaterThan(t.indexOf('Mansur')));
      expect(m, lessThan(t.indexOf('НЕ ПОДТВЕРЖДЕНО')));
      expect(t[m - 1], '-' * 48);
      expect(t[m + 1], '-' * 48);
      expect(rows[m].bold, isFalse);
      expect(rows[m].align, RowAlign.center);
    });

    test('no receipt message row when it is null or empty', () {
      final base = texts(build(receipt()));
      expect(texts(build(receipt(receiptMessage: ''))), base);
      expect(base.where((s) => s == '-' * 48), hasLength(2));
    });

    test('empty receipt builds', () {
      final r = Receipt(storeName: '', items: const [], printedAt: at);
      for (final paper in PaperWidth.values) {
        final t = texts(build(r, paper));
        expect(t.any((s) => s.contains('ИТОГО К ОПЛАТЕ:')), isTrue);
        expect(t.any((s) => s.contains('НАЛИЧНЫМИ')), isFalse);
      }
    });

    test('non-finite item amounts throw with the item label', () {
      for (final r in [
        receipt(price: double.nan),
        receipt(qty: double.infinity),
        receipt(discountPct: double.nan),
      ]) {
        expect(
          () => build(r),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message.toString(),
              'message',
              contains('Трависил'),
            ),
          ),
        );
      }
    });

    test('non-finite receipt amounts throw naming the field', () {
      Matcher names(String field) => throwsA(
        isA<ArgumentError>().having(
          (e) => '${e.name} ${e.message}',
          'error',
          contains(field),
        ),
      );
      expect(() => build(receipt(cash: double.nan)), names('cash'));
      expect(
        () =>
            build(receipt(customerName: 'M', previousBalance: double.infinity)),
        names('previousBalance'),
      );
      expect(
        () => build(receipt(customerName: 'M', currentBalance: double.nan)),
        names('currentBalance'),
      );
    });

    test('-0.0 amounts print as 0', () {
      final t = texts(build(receipt(price: -0.0, cash: 0)));
      expect(t, contains(qtyRow('СДАЧА:', '0', 48)));
      expect(t, contains(qtyRow('ИТОГО К ОПЛАТЕ:', '0', 48)));
    });

    test('custom labels replace the defaults', () {
      final rows = build(
        receipt(),
        PaperWidth.mm80,
        const ReceiptLabels(totalDue: 'JAMI TO‘LOV:'),
      );
      final t = texts(rows);
      expect(t, contains(qtyRow('JAMI TO‘LOV:', '22', 48)));
      expect(t.any((s) => s.contains('ИТОГО')), isFalse);
    });
  });

  group('layoutFor', () {
    test('detailed is case-sensitive; everything else is standard', () {
      expect(layoutFor('detailed'), isA<DetailedLayout>());
      expect(layoutFor('standard'), isA<StandardLayout>());
      expect(layoutFor('Detailed'), isA<StandardLayout>());
      expect(layoutFor(null), isA<StandardLayout>());
      expect(layoutFor('zzz'), isA<StandardLayout>());
    });
  });
}
