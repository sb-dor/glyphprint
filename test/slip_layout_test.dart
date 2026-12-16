import 'dart:math' as math;

import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint/src/layout/layout_helpers.dart';
import 'package:test/test.dart';

import 'support/row_fit.dart';

void main() {
  const layout = SlipLayout();
  const labels = ReceiptLabels(currency: 'сом.');
  final at = DateTime(2026, 8, 4, 12, 27);
  const item = ReceiptItem(
    id: '1',
    label: 'SOF PREMIUM памперс раз 4',
    unit: 'уп',
    price: 135,
    qty: 1,
  );

  Bitmap logo() {
    final b = Bitmap(40, 10);
    for (var y = 0; y < 10; y++) {
      for (var x = 0; x < 40; x++) {
        b.set(x, y);
      }
    }
    return b;
  }

  ShopProfile fullShop({String? name = 'АВТО.ЗАПЧАСТИ', String? qrLink}) =>
      ShopProfile(
        name: name,
        tagline: 'ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО',
        brands: 'Mercedes-Benz, Atego, Actros',
        logo: logo(),
        topNote: 'Перед установкой проверьте артикул',
        bottomNote: 'Обмен исправного товара возможен в течение 3 дней',
        whatsapp: '+992 870 555 597',
        phone: '+992 870 555 597',
        instagram: '@taj_truck_',
        address: 'Душанбе, ул. Айни, 233',
        qrLink: qrLink ?? 'https://example.com/shop',
      );

  Receipt receipt({
    ShopProfile? shop,
    List<ReceiptItem> items = const [item],
    String? slipNumber,
    String? seller,
    String? paymentMethod,
    double? changeGiven,
    double? owed,
    DateTime? owedUntil,
    String? customerName,
    String storeName = '',
  }) => Receipt(
    storeName: storeName,
    items: items,
    printedAt: at,
    slipNumber: slipNumber,
    seller: seller,
    paymentMethod: paymentMethod,
    changeGiven: changeGiven,
    owed: owed,
    owedUntil: owedUntil,
    customerName: customerName,
    shop: shop,
  );

  Receipt full() => receipt(
    shop: fullShop(),
    slipNumber: 'ЧК-20260804-714080',
    seller: 'Сихатфарм Мухаммадсодик',
    paymentMethod: 'наличными',
  );

  List<PrintRow> build(
    Receipt r, [
    PaperWidth paper = PaperWidth.mm80,
    ReceiptLabels l = labels,
  ]) => layout.build(r, paper, l);

  /// One row as comparable data.
  String d(PrintRow r) {
    if (r.spacerDots > 0) return 'SPACER ${r.spacerDots}';
    final img = r.image;
    if (img != null) return 'IMG ${img.width}x${img.height} ${r.align.name}';
    return '${r.text}|${r.bold ? 'B' : '-'}|${r.scale}|${r.heightScale}'
        '|${r.align.name}';
  }

  String t(
    String text, {
    bool bold = false,
    int scale = 1,
    int? hs,
    bool center = false,
  }) => '$text|${bold ? 'B' : '-'}|$scale|$hs|${center ? 'center' : 'left'}';

  List<String> texts(List<PrintRow> rows) => [for (final r in rows) r.text];

  void expectNoDoubleSeparators(List<PrintRow> rows, int cols) {
    final sep = '-' * cols;
    for (var i = 1; i < rows.length; i++) {
      expect(
        rows[i].text == sep && rows[i - 1].text == sep,
        isFalse,
        reason: 'two separators at $i',
      );
    }
  }

  test('full slip on 80 mm yields exactly the expected rows', () {
    final sep = t('-' * 48);
    expect(build(full()).map(d).toList(), [
      'IMG 40x10 center',
      t('АВТО.ЗАПЧАСТИ', bold: true, scale: 3, hs: 3, center: true),
      t('ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО', bold: true, center: true),
      t('Mercedes-Benz, Atego, Actros', bold: true, center: true),
      sep,
      t('ТОВАРНЫЙ ЧЕК', bold: true, center: true),
      t('Чек № ЧК-20260804-714080'),
      t('Дата: 04.08.2026'),
      t('Время: 12:27'),
      t('Продавец: Сихатфарм Мухаммадсодик'),
      sep,
      t('1. SOF PREMIUM памперс раз 4'),
      // 3 + 13 + 21 + 11 = 48
      t('   1 уп x 135,00${' ' * 21}135,00 сом.'),
      sep,
      // 12 + 25 + 11 = 48
      t('Общая сумма:${' ' * 25}135,00 сом.'),
      // 6 + 31 + 11 = 48
      t('ИТОГО:${' ' * 31}135,00 сом.', bold: true, hs: 2),
      t('Оплата: наличными'),
      sep,
      t('Перед установкой проверьте артикул'),
      sep,
      // 49 runes: wrapped at a word boundary.
      // Anti-widow: the lone "дней" pulls "3" down with it.
      t('Обмен исправного товара возможен в течение'),
      t('3 дней'),
      sep,
      t('WhatsApp: +992 870 555 597'),
      t('Телефон: +992 870 555 597'),
      t('Instagram: @taj_truck_'),
      t('Адрес: Душанбе, ул. Айни, 233'),
      // version 2 (25 modules) + 2 * 2 quiet = 29 modules, 6 dots each.
      'SPACER 8',
      'IMG 174x174 center',
      'SPACER 8',
      t('Связаться с АВТО.ЗАПЧАСТИ', center: true),
      sep,
      t('СПАСИБО ЗА ПОКУПКУ!', bold: true, center: true),
      sep,
    ]);
  });

  test('full slip on 58 mm', () {
    final sep = t('-' * 32);
    expect(build(full(), PaperWidth.mm58).map(d).toList(), [
      'IMG 40x10 center',
      t('АВТО.ЗАПЧАСТИ', bold: true, scale: 2, hs: 2, center: true),
      t('ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО', bold: true, center: true),
      t('Mercedes-Benz, Atego, Actros', bold: true, center: true),
      sep,
      t('ТОВАРНЫЙ ЧЕК', bold: true, center: true),
      t('Чек № ЧК-20260804-714080'),
      t('Дата: 04.08.2026'),
      t('Время: 12:27'),
      t('Продавец: Сихатфарм'),
      t('Мухаммадсодик'),
      sep,
      t('1. SOF PREMIUM памперс раз 4'),
      t('   1 уп x 135,00${' ' * 5}135,00 сом.'),
      sep,
      t('Общая сумма:${' ' * 9}135,00 сом.'),
      t('ИТОГО:${' ' * 15}135,00 сом.', bold: true, hs: 2),
      t('Оплата: наличными'),
      sep,
      // Anti-widow: the lone "артикул" pulls "проверьте" down with it.
      t('Перед установкой'),
      t('проверьте артикул'),
      sep,
      t('Обмен исправного товара возможен'),
      t('в течение 3 дней'),
      sep,
      t('WhatsApp: +992 870 555 597'),
      t('Телефон: +992 870 555 597'),
      t('Instagram: @taj_truck_'),
      t('Адрес: Душанбе, ул. Айни, 233'),
      'SPACER 8',
      'IMG 174x174 center',
      'SPACER 8',
      t('Связаться с АВТО.ЗАПЧАСТИ', center: true),
      sep,
      t('СПАСИБО ЗА ПОКУПКУ!', bold: true, center: true),
      sep,
    ]);
  });

  test('the full slip renders on both papers', () {
    for (final paper in PaperWidth.values) {
      final bmp = RowRenderer(paper: paper).render(build(full(), paper));
      expect(bmp.width, paper.dots);
      expect(bmp.height, greaterThan(174 + 10));
    }
  });

  test('QR row holds the encoded link', () {
    final qr = build(full()).firstWhere((r) => r.image?.width == 174).image!;
    final expected = QrCode.encode(
      'https://example.com/shop',
      ecc: QrEcc.medium,
    ).toBitmap(moduleSize: 6, quietZone: 2);
    expect(qr.toDebugString(), expected.toDebugString());
  });

  test(
    'no shop and no optional fields: title, meta, items, totals, thanks',
    () {
      final sep = '-' * 48;
      final rows = build(receipt());
      expect(texts(rows), [
        'ТОВАРНЫЙ ЧЕК',
        'Дата: 04.08.2026',
        'Время: 12:27',
        sep,
        '1. SOF PREMIUM памперс раз 4',
        '   1 уп x 135,00${' ' * 21}135,00 сом.',
        sep,
        'Общая сумма:${' ' * 25}135,00 сом.',
        'ИТОГО:${' ' * 31}135,00 сом.',
        sep,
        'СПАСИБО ЗА ПОКУПКУ!',
        sep,
      ]);
      expect(rows.any((r) => r.image != null), isFalse);
      expectNoDoubleSeparators(rows, 48);
    },
  );

  test('no items: still prints and no doubled separators', () {
    final rows = build(receipt(items: const []));
    expectNoDoubleSeparators(rows, 48);
    expect(texts(rows), contains('ИТОГО:${' ' * 33}0,00 сом.'));
  });

  test('blank, dash-only and empty fields are not printed', () {
    final rows = build(
      receipt(
        shop: const ShopProfile(
          name: '  ',
          tagline: '—',
          brands: '-–—',
          topNote: '',
          bottomNote: ' - ',
          whatsapp: '\t',
          phone: '–',
          instagram: '',
          address: '   ',
          qrLink: '',
        ),
        slipNumber: ' ',
        seller: '-',
        paymentMethod: '—',
        customerName: '',
      ),
    );
    expect(texts(rows).first, 'ТОВАРНЫЙ ЧЕК');
    expect(rows.length, build(receipt()).length);
    expectNoDoubleSeparators(rows, 48);
  });

  test('control characters become spaces and values are trimmed', () {
    final rows = build(receipt(seller: '  Ivan\nPetrov\t'));
    expect(texts(rows), contains('Продавец: Ivan Petrov'));
  });

  test('customer line', () {
    final t0 = texts(build(receipt(customerName: 'Мансур')));
    expect(t0.indexOf('Клиент: Мансур'), 3);
    expect(t0.sublist(0, 3), [
      'ТОВАРНЫЙ ЧЕК',
      'Дата: 04.08.2026',
      'Время: 12:27',
    ]);
  });

  test('change above zero prints its row, zero does not', () {
    final row = 'Сдача:${' ' * 33}5,00 сом.';
    expect(texts(build(receipt(changeGiven: 5))), contains(row));
    final none = texts(build(receipt(changeGiven: 0)));
    expect(none.any((s) => s.startsWith('Сдача:')), isFalse);
  });

  test('owed with a date prints both', () {
    final t0 = texts(build(receipt(owed: 20, owedUntil: DateTime(2026, 9, 1))));
    expect(t0, contains('Долг:${' ' * 33}20,00 сом.'));
    expect(t0, contains('Срок: 01.09.2026'));
    final zero = texts(build(receipt(owed: 0, owedUntil: DateTime(2026))));
    expect(zero.any((s) => s.startsWith('Долг:')), isFalse);
    expect(zero.any((s) => s.startsWith('Срок:')), isFalse);
  });

  test('item with sku and discount', () {
    const disc = ReceiptItem(
      id: '1',
      label: 'Фильтр',
      unit: 'шт',
      price: 100,
      qty: 1.5,
      discountPct: 10,
      sku: 'A-42',
    );
    final t0 = texts(build(receipt(items: const [disc])));
    expect(t0.sublist(t0.indexOf('1. Фильтр'), t0.indexOf('1. Фильтр') + 4), [
      '1. Фильтр',
      '   Артикул: A-42',
      // 3 + 15 + 19 + 11 = 48
      '   1,5 шт x 100,00${' ' * 19}150,00 сом.',
      // 3 + 11 + 23 + 11 = 48
      '   Скидка: 10%${' ' * 23}-15,00 сом.',
    ]);
    expect(t0, contains('Общая сумма:${' ' * 25}150,00 сом.'));
    expect(t0, contains('Скидка:${' ' * 30}-15,00 сом.'));
    expect(t0, contains('ИТОГО:${' ' * 31}135,00 сом.'));
  });

  test('discounted items: quantity-row amounts add up to the subtotal', () {
    const a = ReceiptItem(
      id: '1',
      label: 'Фильтр',
      unit: 'шт',
      price: 100,
      qty: 1.5,
      discountPct: 10,
    );
    const b = ReceiptItem(
      id: '2',
      label: 'Ремень',
      unit: 'шт',
      price: 40,
      qty: 2,
      discountPct: 25,
    );
    final t0 = texts(build(receipt(items: const [a, b])));
    double amount(String row) => double.parse(
      row
          .trim()
          .split(RegExp(r' +'))
          .reversed
          .elementAt(1)
          .replaceAll(',', '.'),
    );
    final qtyRows = t0.where((s) => s.startsWith('   ') && s.contains(' x '));
    expect(qtyRows.length, 2);
    final sum = qtyRows.map(amount).reduce((x, y) => x + y);
    final subtotal = t0.singleWhere((s) => s.startsWith('Общая сумма:'));
    expect(subtotal, 'Общая сумма:${' ' * 25}230,00 сом.');
    expect(sum, closeTo(amount(subtotal), 1e-9));
    expect(t0, contains('ИТОГО:${' ' * 31}195,00 сом.'));
  });

  test('a 60-rune name uses scale 1 and is wrapped by the layout', () {
    final name = '${List.filled(5, 'Шиномонтаж').join(' ')} Север';
    expect(name.runes.length, 60);
    final rows = build(receipt(shop: ShopProfile(name: name)));
    final nameRows = rows.takeWhile((r) => r.text != '-' * 48).toList();
    expect(nameRows.length, 2);
    for (final row in nameRows) {
      expect(row.text.runes.length, lessThanOrEqualTo(48));
      expect(row.scale, 1);
      expect(row.heightScale, 2);
      expect(row.bold, isTrue);
      expect(row.align, RowAlign.center);
    }
    expect(nameRows.map((r) => r.text).join(' '), name);
  });

  test('a scaled name wraps at cols ~/ scale', () {
    // 15 runes on 58 mm: scale 32 ~/ 15 = 2, so at most 16 runes a line.
    final rows = build(
      receipt(shop: const ShopProfile(name: 'АБВ ГДЕ ЖЗИ КЛМ')),
      PaperWidth.mm58,
    );
    expect(rows.first.scale, 2);
    expectRowsFit(rows, PaperWidth.mm58);
  });

  test('shop name falls back to storeName', () {
    final rows = build(
      receipt(
        storeName: ' Магазин ',
        shop: const ShopProfile(qrLink: 'https://example.com/shop'),
      ),
    );
    expect(rows.first.text, 'Магазин');
    expect(rows.first.scale, 3);
    expect(texts(rows), contains('Связаться с Магазин'));
    final blank = build(
      receipt(
        storeName: 'Магазин',
        shop: const ShopProfile(name: ' — '),
      ),
    );
    expect(blank.first.text, 'Магазин');
    expect(build(receipt(storeName: 'Магазин')).first.text, 'Магазин');
  });

  group('rows never rely on the renderer cutting', () {
    const stressLabels = ReceiptLabels(
      currency: 'теңге',
      sellerLabel: 'Жауапты сатушы-кеңесші (аға менеджер):',
      slipSubtotal: 'Жеңілдіктерге дейінгі жалпы сома:',
      slipTitle: 'САТУ ЧЕГІ ЖӘНЕ КЕПІЛДІК ТАЛОНЫ БІР ҚҰЖАТТА',
      markupLabel: 'Жедел тапсырыс үстемесі (бағаға қосымша):',
    );
    Receipt stress() => Receipt(
      storeName: '',
      printedAt: at,
      slipNumber: 'ЧК-20261211-000417-0000000000000000000000000000',
      seller: 'Айгүл Серікқызы Нұрсұлтанова-Жұмабекова',
      customerName: 'Жауапкершілігі шектеулі серіктестік «Ұлы Дала»',
      paymentMethod: 'банк картасы арқылы, бөліп төлеу 12 ай',
      changeGiven: 1234567.5,
      owed: 98765432.1,
      owedUntil: DateTime(2027),
      items: const [
        ReceiptItem(
          id: '1',
          label: 'Тежегіш табандары, алдыңғы, жүк көліктеріне арналған',
          unit: 'комплект',
          price: 18900000,
          qty: 12,
          discountPct: 12.5,
          sku: 'OF-1042-XXL-0000000000000000000000000000000000000000',
        ),
        ReceiptItem(
          id: '2',
          label: 'Майсүзгішайырбастауғаарналғанқұрылғы',
          unit: 'дана',
          price: 2500,
          qty: 2,
        ),
        ReceiptItem(
          id: '3',
          label: 'Өте қымбат жабдық, жеделдетілген тапсырыс бойынша',
          unit: 'комплект',
          price: 9876543210,
          qty: 123,
          discountPct: -37.5,
        ),
        ReceiptItem(
          id: '4',
          label: 'Қайтарылған жабдық, жеделдетілген тапсырыс',
          unit: 'дана',
          price: 123456789,
          qty: -7,
          discountPct: -12.5,
        ),
      ],
      shop: const ShopProfile(
        name: 'ЖҮК КӨЛІКТЕРІНЕ ҚОСАЛҚЫ БӨЛШЕКТЕР ОРТАЛЫҒЫ',
        tagline: 'ЖҮК КӨЛІКТЕРІНЕ ҚОСАЛҚЫ БӨЛШЕКТЕР',
        whatsapp: '+000 000 00 00 00',
        address: 'Қала, Үлгі көшесі, 1, бизнес-орталық «Алатау», 3-қабат',
        qrLink: 'https://example.com/shop',
      ),
    );

    for (final paper in PaperWidth.values) {
      test('stress receipt on ${paper.name}', () {
        final rows = build(stress(), paper, stressLabels);
        expectRowsFit(rows, paper);
        expectNoDoubleSeparators(rows, paper.cols);
      });
    }

    test('58 mm quantity row that does not fit splits, amount right', () {
      const kit = ReceiptItem(
        id: '1',
        label: 'Комплект',
        unit: 'компл',
        price: 18900,
        qty: 1,
      );
      final t0 = texts(build(receipt(items: const [kit]), PaperWidth.mm58));
      final i = t0.indexOf('1. Комплект');
      // '18900,00 сом.' is 13 runes, right-aligned in 29 after the indent.
      expect(t0.sublist(i, i + 3), [
        '1. Комплект',
        '   1 компл x 18900,00',
        '   ${' ' * 16}18900,00 сом.',
      ]);
      expect(t0[i + 2].runes.length, 32);
    });

    test('58 mm item discount row that does not fit splits', () {
      const big = ReceiptItem(
        id: '1',
        label: 'Пресс',
        unit: 'шт',
        price: 10000000,
        qty: 1,
        discountPct: 12.5,
      );
      final t0 = texts(build(receipt(items: const [big]), PaperWidth.mm58));
      final i = t0.indexOf('   Скидка: 12,5%');
      expect(i, isNot(-1));
      // '-1250000,00 сом.' is 16 runes: 13 spaces in the 29-rune width.
      expect(t0[i + 1], '   ${' ' * 13}-1250000,00 сом.');
      expect(t0[i + 1].runes.length, 32);
    });

    test(
      'a long total label splits ИТОГО into two bold double-height rows',
      () {
        const long = ReceiptLabels(
          currency: 'сом.',
          slipTotal: 'ИТОГО К ОПЛАТЕ С УЧЁТОМ ВСЕХ СКИДОК И НАЦЕНОК:',
        );
        final rows = build(receipt(), PaperWidth.mm80, long);
        final i = rows.indexWhere((r) => r.text.startsWith('ИТОГО К ОПЛАТЕ'));
        expect(rows[i].text, 'ИТОГО К ОПЛАТЕ С УЧЁТОМ ВСЕХ СКИДОК И НАЦЕНОК:');
        expect(rows[i + 1].text, '${' ' * 37}135,00 сом.');
        for (final r in rows.sublist(i, i + 2)) {
          expect(r.bold, isTrue);
          expect(r.heightScale, 2);
          expect(r.scale, 1);
        }
      },
    );

    test('80 mm long item name wraps at words with a hanging indent', () {
      const label =
          'Колодки тормозные передние для грузовых автомобилей Mercedes-Benz '
          'Actros';
      const long = ReceiptItem(
        id: '1',
        label: label,
        unit: 'шт',
        price: 100,
        qty: 1,
      );
      final t0 = texts(build(receipt(items: const [long])));
      final i = t0.indexWhere((s) => s.startsWith('1. '));
      expect(t0.sublist(i, i + 2), [
        '1. Колодки тормозные передние для грузовых',
        '   автомобилей Mercedes-Benz Actros',
      ]);
    });

    test('labelled, title, thanks and caption rows wrap', () {
      const long = ReceiptLabels(
        currency: 'сом.',
        slipTitle: 'ТОВАРНЫЙ ЧЕК И ГАРАНТИЙНЫЙ ТАЛОН НА ЗАПАСНЫЕ ЧАСТИ',
        thanks: 'СПАСИБО ЗА ПОКУПКУ! ЖДЁМ ВАС СНОВА В НАШЕМ МАГАЗИНЕ!',
        contactWith: 'Отсканируйте код, чтобы связаться с магазином',
      );
      final rows = build(
        receipt(
          seller: 'Сихатфарм Мухаммадсодик Абдурахмонович',
          shop: const ShopProfile(
            name: 'АВТО.ЗАПЧАСТИ',
            qrLink: 'https://example.com/shop',
          ),
        ),
        PaperWidth.mm58,
        long,
      );
      expectRowsFit(rows, PaperWidth.mm58);
      final title = rows.where((r) => r.text.startsWith('ТОВАРНЫЙ ЧЕК'));
      expect(title.single.bold, isTrue);
      expect(title.single.align, RowAlign.center);
    });
  });

  test('returns: negative quantity prints no double minus', () {
    const back = ReceiptItem(
      id: '1',
      label: 'Возврат',
      unit: 'шт',
      price: 100,
      qty: -1,
      discountPct: 10,
    );
    final t0 = texts(build(receipt(items: const [back])));
    expect(t0.any((s) => s.contains('--') && !s.startsWith('---')), isFalse);
    expect(t0, contains('   -1 шт x 100,00${' ' * 19}-100,00 сом.'));
    expect(t0, contains('   Скидка: 10%${' ' * 24}10,00 сом.'));
    expect(t0, contains('Общая сумма:${' ' * 24}-100,00 сом.'));
    expect(t0, contains('Скидка:${' ' * 31}10,00 сом.'));
    expect(t0, contains('ИТОГО:${' ' * 31}-90,00 сом.'));
  });

  const markupItem = ReceiptItem(
    id: '1',
    label: 'Срочный заказ',
    unit: 'шт',
    price: 100,
    qty: 1,
    discountPct: -10,
  );

  /// The rows from the first item up to (not including) the payment row.
  List<String> itemsAndTotals(List<PrintRow> rows) {
    final all = rows.map(d).toList();
    final from = all.indexWhere((r) => r.startsWith('1. '));
    final to = all.indexWhere((r) => r.startsWith('Оплата:'));
    return all.sublist(from < 0 ? 0 : from, to < 0 ? all.length : to);
  }

  group('totals add up in whole cents', () {
    final amountRe = RegExp(r'(-|\+)?(\d+),(\d\d) сом\.$');

    /// The amount at the end of [row] in cents, or null.
    int? cents(String row) {
      final m = amountRe.firstMatch(row);
      if (m == null) return null;
      final v = int.parse(m[2]!) * 100 + int.parse(m[3]!);
      return m[1] == '-' ? -v : v;
    }

    int? totalsRow(List<String> rows, String prefix) {
      for (final r in rows) {
        if (r.startsWith(prefix) && !r.contains('%')) return cents(r);
      }
      return null;
    }

    test('+6% and -4% on two 0,10 items: no rounding drift, no +0,00', () {
      const up = ReceiptItem(
        id: '1',
        label: 'A',
        unit: 'шт',
        price: 0.1,
        qty: 1,
        discountPct: -6,
      );
      const down = ReceiptItem(
        id: '2',
        label: 'B',
        unit: 'шт',
        price: 0.1,
        qty: 1,
        discountPct: 4,
      );
      final t0 = texts(build(receipt(items: const [up, down])));
      // 20 + 1 (markup 0,006 -> 0,01) - 0 (discount 0,004 -> 0,00) = 21.
      expect(totalsRow(t0, 'Общая сумма:'), 20);
      expect(totalsRow(t0, 'Скидка:'), isNull);
      expect(totalsRow(t0, 'Наценка:'), 1);
      expect(totalsRow(t0, 'ИТОГО:'), 21);
    });

    test(
      'markups that round to zero print no markup row, sign after rounding',
      () {
        const tiny = ReceiptItem(
          id: '1',
          label: 'A',
          unit: 'шт',
          price: 0.1,
          qty: 1,
          discountPct: -4,
        );
        final t0 = texts(build(receipt(items: const [tiny])));
        expect(t0.any((s) => s.contains('Наценка')), isFalse);
        expect(totalsRow(t0, 'ИТОГО:'), 10);
        // A tiny negative markup (a return) must not print a sign or a row.
        const back = ReceiptItem(
          id: '1',
          label: 'A',
          unit: 'шт',
          price: 0.1,
          qty: -1,
          discountPct: -4,
        );
        final t1 = texts(build(receipt(items: const [back])));
        expect(t1.any((s) => s.contains('Наценка')), isFalse);
      },
    );

    test('500 pseudo-random receipts: rows add up and fit the paper', () {
      final rnd = math.Random(20261216);
      const pcts = [null, 0.0, 5.0, 10.0, 12.5, 33.3, -3.0, -6.0, -10.0, -0.7];
      for (var n = 0; n < 500; n++) {
        final items = [
          for (var i = 0; i < 1 + rnd.nextInt(5); i++)
            ReceiptItem(
              id: '$i',
              label: 'Товар $n-$i',
              unit: 'шт',
              price: rnd.nextInt(100000) / 100,
              qty: (rnd.nextInt(40) + 1) * (rnd.nextInt(6) == 0 ? -0.25 : 0.25),
              discountPct: pcts[rnd.nextInt(pcts.length)],
            ),
        ];
        for (final paper in PaperWidth.values) {
          final rows = build(receipt(items: items), paper);
          expectRowsFit(rows, paper, reason: 'receipt $n');
          final t0 = texts(rows);
          final why = 'receipt $n ${paper.name}';
          final sub = totalsRow(t0, 'Общая сумма:')!;
          final disc = totalsRow(t0, 'Скидка:') ?? 0;
          final mark = totalsRow(t0, 'Наценка:') ?? 0;
          final total = totalsRow(t0, 'ИТОГО:')!;
          expect(sub + disc + mark, total, reason: why);
          // No zero-amount discount or markup row anywhere.
          for (final r in t0) {
            if (r.contains('Скидка:') || r.contains('Наценка:')) {
              expect(cents(r), isNot(0), reason: '$why: "$r"');
            }
          }
          if (paper == PaperWidth.mm80) {
            // The per-item rows add up to the totals rows.
            var itemSub = 0, itemDisc = 0, itemMark = 0;
            for (final r in t0) {
              if (!r.startsWith('   ')) continue;
              final c = cents(r);
              if (c == null) continue;
              if (r.startsWith('   Скидка:')) {
                itemDisc += c;
              } else if (r.startsWith('   Наценка:')) {
                itemMark += c;
              } else {
                itemSub += c;
              }
            }
            expect(itemSub, sub, reason: why);
            expect(itemDisc, disc, reason: why);
            expect(itemMark, mark, reason: why);
          }
        }
      }
    });
  });

  test('item names of numbers 10 and up hang at the 3-space indent', () {
    final items = [
      for (var i = 1; i <= 10; i++)
        ReceiptItem(
          id: '$i',
          label: i == 10
              ? 'Очень длинное название товара которое переносится'
              : 'Товар $i',
          unit: 'шт',
          price: 10,
          qty: 1,
          sku: i == 10 ? 'ABC-1' : null,
        ),
    ];
    final t0 = texts(build(receipt(items: items), PaperWidth.mm58));
    final at10 = t0.indexWhere((s) => s.startsWith('10. '));
    expect(t0.sublist(at10, at10 + 5), [
      '10. Очень длинное название',
      '   товара которое переносится',
      '   Артикул: ABC-1',
      '   1 шт x 10,00       10,00 сом.',
      '-' * 32,
    ]);
  });

  test('a negative discountPct is a markup row, not a discount row', () {
    final t0 = texts(build(receipt(items: const [markupItem])));
    expect(t0.any((s) => s.contains('Скидка')), isFalse);
    expect(t0, contains('ИТОГО:${' ' * 31}110,00 сом.'));
  });

  test('a marked-up item on 80 mm: item markup row and totals row', () {
    final rows = itemsAndTotals(
      build(receipt(items: const [markupItem], paymentMethod: 'наличными')),
    );
    final sep = t('-' * 48);
    expect(rows, [
      t('1. Срочный заказ'),
      // 3 + 13 + 21 + 11 = 48
      t('   1 шт x 100,00${' ' * 21}100,00 сом.'),
      // 3 + 12 + 22 + 11 = 48
      t('   Наценка: 10%${' ' * 22}+10,00 сом.'),
      sep,
      // 12 + 25 + 11 = 48
      t('Общая сумма:${' ' * 25}100,00 сом.'),
      // 8 + 29 + 11 = 48
      t('Наценка:${' ' * 29}+10,00 сом.'),
      t('ИТОГО:${' ' * 31}110,00 сом.', bold: true, hs: 2),
    ]);
  });

  test('a marked-up item on 58 mm: item markup row and totals row', () {
    final rows = itemsAndTotals(
      build(
        receipt(items: const [markupItem], paymentMethod: 'наличными'),
        PaperWidth.mm58,
      ),
    );
    final sep = t('-' * 32);
    expect(rows, [
      t('1. Срочный заказ'),
      // 3 + 13 + 5 + 11 = 32
      t('   1 шт x 100,00${' ' * 5}100,00 сом.'),
      // 3 + 12 + 6 + 11 = 32
      t('   Наценка: 10%${' ' * 6}+10,00 сом.'),
      sep,
      t('Общая сумма:${' ' * 9}100,00 сом.'),
      t('Наценка:${' ' * 13}+10,00 сом.'),
      t('ИТОГО:${' ' * 15}110,00 сом.', bold: true, hs: 2),
    ]);
  });

  test('markup and discount together add up in the totals', () {
    const discounted = ReceiptItem(
      id: '2',
      label: 'Товар',
      unit: 'шт',
      price: 50,
      qty: 2,
      discountPct: 20,
    );
    final t0 = texts(build(receipt(items: const [markupItem, discounted])));
    // 100 + 100 - 20 + 10 = 190
    expect(t0, contains('Общая сумма:${' ' * 25}200,00 сом.'));
    expect(t0, contains('Скидка:${' ' * 30}-20,00 сом.'));
    expect(t0, contains('Наценка:${' ' * 29}+10,00 сом.'));
    expect(t0, contains('ИТОГО:${' ' * 31}190,00 сом.'));
  });

  test('a returned marked-up item prints a single minus sign, no plus', () {
    const back = ReceiptItem(
      id: '1',
      label: 'Возврат',
      unit: 'шт',
      price: 100,
      qty: -1,
      discountPct: -10,
    );
    final t0 = texts(build(receipt(items: const [back])));
    expect(t0, contains('   Наценка: 10%${' ' * 22}-10,00 сом.'));
    expect(t0, contains('Наценка:${' ' * 29}-10,00 сом.'));
    expect(t0, contains('ИТОГО:${' ' * 30}-110,00 сом.'));
  });

  test('a custom markupLabel is used in both places', () {
    final t0 = texts(
      build(
        receipt(items: const [markupItem]),
        PaperWidth.mm80,
        const ReceiptLabels(currency: 'сом.', markupLabel: 'Ustama:'),
      ),
    );
    expect(t0.where((s) => s.contains('Ustama:')), hasLength(2));
    expect(t0.any((s) => s.contains('Наценка')), isFalse);
  });

  test('no markup row appears without a markup', () {
    final t0 = texts(build(full()));
    expect(t0.any((s) => s.contains('Наценка')), isFalse);
  });

  test('a short name is capped at scale 3', () {
    final row = build(receipt(shop: const ShopProfile(name: 'AB'))).first;
    expect(row.scale, 3);
    expect(row.heightScale, 3);
  });

  test('long tagline wraps at word boundaries within cols', () {
    final words = List.filled(20, 'запчасти').join(' ');
    final rows = build(receipt(shop: ShopProfile(tagline: words)));
    final tag = rows.takeWhile((r) => r.text != '-' * 48).toList();
    expect(tag.length, greaterThan(1));
    for (final r in tag) {
      expect(r.text.runes.length, lessThanOrEqualTo(48));
      expect(r.bold, isTrue);
      expect(r.align, RowAlign.center);
    }
    expect(tag.map((r) => r.text).join(' '), words);
  });

  test('a word longer than the paper is split, never clipped', () {
    final word = 'Я' * 70;
    final rows = build(receipt(shop: ShopProfile(topNote: word)));
    final i = texts(rows).indexOf('Я' * 48);
    expect(i, isNot(-1));
    expect(rows[i + 1].text, 'Я' * 22);
  });

  group('QR link', () {
    for (final link in [
      'ftp://x',
      'https://a b',
      'https://пример.рф/магазин',
      'https://example.com/${'a' * 280}',
      'example.com',
      'https://',
    ]) {
      test(
        'invalid "${link.length > 30 ? '${link.substring(0, 30)}...' : link}"'
        ' prints no QR and no contact row',
        () {
          final rows = build(receipt(shop: fullShop(qrLink: link)));
          expect(rows.where((r) => r.image != null).length, 1); // logo only
          expect(texts(rows).any((s) => s.startsWith('Связаться с')), isFalse);
        },
      );
    }

    test('valid link gives one image row within the paper', () {
      for (final paper in PaperWidth.values) {
        final rows = build(
          receipt(
            shop: ShopProfile(qrLink: 'https://example.com/${'q' * 200}'),
          ),
          paper,
        );
        final images = rows.where((r) => r.image != null).toList();
        expect(images.length, 1);
        expect(images.single.image!.width, lessThanOrEqualTo(paper.dots));
        // No name: no contact row.
        expect(texts(rows).any((s) => s.startsWith('Связаться с')), isFalse);
      }
    });

    test('a 256-character link still fits on 58 mm', () {
      final link = 'https://example.com/${'q' * (256 - 20)}';
      expect(link.length, 256);
      final rows = build(
        receipt(shop: ShopProfile(qrLink: link)),
        PaperWidth.mm58,
      );
      final img = rows.singleWhere((r) => r.image != null).image!;
      expect(img.width, lessThanOrEqualTo(384));
    });
  });

  test('58 mm justified rows are exactly 32 runes', () {
    const marked = ReceiptItem(
      id: '2',
      label: 'Срочный',
      unit: 'шт',
      price: 100,
      qty: 1,
      discountPct: -10,
    );
    final rows = build(
      receipt(changeGiven: 5, owed: 12.5, items: const [item, item, marked]),
      PaperWidth.mm58,
    );
    final justified = texts(rows).where(
      (s) =>
          s.startsWith('   ') ||
          s.startsWith('Общая') ||
          s.startsWith('Наценка') ||
          s.startsWith('ИТОГО') ||
          s.startsWith('Сдача') ||
          s.startsWith('Долг'),
    );
    // 2 x (qty) + qty + markup + subtotal + markup total + total + change +
    // owed.
    expect(justified.length, 9);
    for (final s in justified) {
      expect(s.runes.length, 32, reason: s);
    }
  });

  test('NaN amounts throw ArgumentError', () {
    const bad = ReceiptItem(
      id: '1',
      label: 'Broken item',
      unit: 'u',
      price: double.nan,
      qty: 1,
    );
    expect(
      () => build(receipt(items: const [bad])),
      throwsA(
        isA<ArgumentError>().having(
          (e) => e.toString(),
          'message',
          contains('"Broken item"'),
        ),
      ),
    );
    expect(
      () => build(receipt(changeGiven: double.infinity)),
      throwsArgumentError,
    );
    expect(() => build(receipt(owed: double.nan)), throwsArgumentError);
  });

  test('label overrides apply', () {
    const en = ReceiptLabels(
      slipTitle: 'SALES SLIP',
      date: 'Date:',
      timeLabel: 'Time:',
      slipSubtotal: 'Subtotal:',
      slipTotal: 'TOTAL:',
      thanks: 'THANK YOU!',
      currency: 'USD',
    );
    final t0 = texts(build(receipt(), PaperWidth.mm80, en));
    expect(t0.first, 'SALES SLIP');
    expect(t0, contains('Date: 04.08.2026'));
    expect(t0, contains('Time: 12:27'));
    expect(t0, contains('TOTAL:${' ' * 32}135,00 USD'));
    expect(t0, contains('THANK YOU!'));
  });

  test('blank title and thanks labels print no empty rows', () {
    const blank = ReceiptLabels(slipTitle: '', thanks: ' ', currency: 'сом.');
    final rows = build(receipt(), PaperWidth.mm80, blank);
    expect(rows.first.text, 'Дата: 04.08.2026');
    expect(rows.any((r) => r.text.trim().isEmpty), isFalse);
    expect(rows.last.text, '-' * 48);
    expectNoDoubleSeparators(rows, 48);
  });

  test("layoutFor('slip') is a SlipLayout; others unchanged", () {
    expect(layoutFor('slip'), isA<SlipLayout>());
    expect(layoutFor('detailed'), isA<DetailedLayout>());
    expect(layoutFor(null), isA<StandardLayout>());
    expect(layoutFor('Slip'), isA<StandardLayout>());
  });

  group('formatMoney', () {
    test('two decimals with a comma', () {
      expect(formatMoney(135), '135,00');
      expect(formatMoney(0.5), '0,50');
      expect(formatMoney(20.9), '20,90');
      expect(formatMoney(1.005 + 1e-9), '1,01');
      expect(formatMoney(-15), '-15,00');
      expect(formatMoney(1234567.891), '1234567,89');
    });

    test('negative zero and values rounding to zero print 0,00', () {
      expect(formatMoney(-0.0), '0,00');
      expect(formatMoney(-0.001), '0,00');
    });

    test('NaN and infinity throw', () {
      expect(() => formatMoney(double.nan), throwsArgumentError);
      expect(() => formatMoney(double.infinity), throwsArgumentError);
      expect(() => formatMoney(double.negativeInfinity), throwsArgumentError);
    });

    test('1e13 and above throw with a clear message, below prints', () {
      expect(formatMoney(9999999999999.99), '9999999999999,99');
      expect(formatMoney(-9999999999999.99), '-9999999999999,99');
      for (final v in [1e13, -1e13, 1e15, -1e15, 1e21, -1e21, 1e300]) {
        expect(
          () => formatMoney(v),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.toString(),
              'message',
              contains('1e13'),
            ),
          ),
          reason: '$v',
        );
      }
    });
  });
}
