@TestOn('vm')
library;

import 'dart:io';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

Receipt fixedReceipt() => Receipt(
  storeName: 'Дўкон «Нур» Doʻkon',
  printedAt: DateTime(2026, 4, 15, 15, 13),
  items: const [
    ReceiptItem(
      id: '1',
      label: 'Молоко пастеризованное',
      unit: 'шт',
      price: 12500,
      qty: 2,
    ),
    ReceiptItem(
      id: '2',
      label: 'Oʻzbek noni, gʻalla',
      unit: 'dona',
      price: 4000,
      qty: 3,
    ),
    ReceiptItem(
      id: '3',
      label: 'Қазақ әні ғұқңөүһі',
      unit: 'кг',
      price: 8750.5,
      qty: 1.5,
    ),
  ],
);

void main() {
  for (final entry in {
    'standard_80': PaperWidth.mm80,
    'standard_58': PaperWidth.mm58,
  }.entries) {
    test('golden ${entry.key}', () {
      final actual = GlyphPrinter(
        paper: entry.value,
      ).renderBitmap(fixedReceipt()).toDebugString();
      final file = File('test/golden/${entry.key}.txt');
      if (Platform.environment['UPDATE_GOLDENS'] == '1') {
        file.writeAsStringSync(actual);
      }
      expect(file.existsSync(), isTrue, reason: 'run with UPDATE_GOLDENS=1');
      expect(actual, file.readAsStringSync());
    });
  }
}
