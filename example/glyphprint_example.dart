import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';

/// Kazakh captions. Only `ReceiptLabels.ru` ships with the package; for any
/// other language pass your own strings like this.
const kazakhLabels = ReceiptLabels(
  date: 'Күні:',
  name: 'Атауы',
  nameShort: 'Ат',
  qty: 'Саны',
  price: 'Бағасы',
  sum: 'Сомасы',
  subtotal: 'БАРЛЫҒЫ:',
  discountTotal: 'Жеңілдік сомасы:',
  discount: 'Жеңілдік',
  totalDue: 'ТӨЛЕУГЕ:',
  cash: 'ҚОЛМА-ҚОЛ:',
  change: 'ҚАЙТАРЫМ:',
  currency: 'теңге',
);

/// Uzbek (Latin) captions, with the modifier letters ʻ and ʼ.
const uzbekLabels = ReceiptLabels(
  date: 'Sana:',
  name: 'Nomi',
  nameShort: 'Nom',
  qty: 'Miqdor',
  price: 'Narx',
  sum: 'Summa',
  subtotal: 'JAMI:',
  discountTotal: 'Chegirma summasi:',
  discount: 'Chegirma',
  totalDue: 'TOʻLOV UCHUN:',
  cash: 'NAQD:',
  change: 'QAYTIM:',
  currency: 'soʻm',
);

/// A small sample receipt in the given [language] (`ru`, `kk` or `uz`).
Receipt exampleReceipt({String language = 'ru'}) {
  final (store, items) = switch (language) {
    'kk' => (
      'Дүкен «Әлем»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Қант, ұсақ',
          unit: 'кг',
          price: 950,
          qty: 2,
        ),
        ReceiptItem(
          id: '2',
          label: 'Нан',
          unit: 'дана',
          price: 180,
          qty: 3,
          discountPct: 10,
        ),
      ],
    ),
    'uz' => (
      'Doʻkon «Gʻoya»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Oʻrik quritilgan',
          unit: 'kg',
          price: 38000,
          qty: 1.5,
        ),
        ReceiptItem(
          id: '2',
          label: 'Non',
          unit: 'dona',
          price: 4000,
          qty: 3,
          discountPct: 10,
        ),
      ],
    ),
    _ => (
      'Магазин «Ёлочка»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Хлеб белый',
          unit: 'шт',
          price: 4000,
          qty: 2,
        ),
        ReceiptItem(
          id: '2',
          label: 'Молоко 3,2%',
          unit: 'л',
          price: 12500,
          qty: 1.5,
          discountPct: 5,
        ),
      ],
    ),
  };
  return Receipt(
    storeName: store,
    items: items,
    printedAt: DateTime(2026, 12, 11, 14, 30),
    cash: 100000,
  );
}

/// The printer for the example [language].
GlyphPrinter examplePrinter({
  String language = 'ru',
  PaperWidth paper = PaperWidth.mm80,
}) {
  final labels = switch (language) {
    'kk' => kazakhLabels,
    'uz' => uzbekLabels,
    _ => ReceiptLabels.ru,
  };
  return GlyphPrinter(paper: paper, labels: labels);
}

/// Renders the example receipt to the bytes a printer would receive.
Uint8List buildExampleReceiptBytes({
  String language = 'ru',
  PaperWidth paper = PaperWidth.mm80,
}) => examplePrinter(
  language: language,
  paper: paper,
).render(exampleReceipt(language: language));

/// Prints the Russian example on a network printer.
///
/// Replace the address with your printer's; port 9100 is the default.
Future<void> main() async {
  await examplePrinter().print(
    exampleReceipt(),
    via: TcpTransport(host: '192.168.1.100'),
  );
}
