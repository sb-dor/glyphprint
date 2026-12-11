import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  group('PaperWidth', () {
    test('fromMm maps 58 to mm58 and everything else to mm80', () {
      expect(PaperWidth.fromMm(58), PaperWidth.mm58);
      expect(PaperWidth.fromMm(80), PaperWidth.mm80);
      expect(PaperWidth.fromMm(null), PaperWidth.mm80);
      expect(PaperWidth.fromMm(100), PaperWidth.mm80);
    });

    test('dots, cols and mm', () {
      expect(PaperWidth.mm58.dots, 384);
      expect(PaperWidth.mm80.dots, 576);
      expect(PaperWidth.mm58.cols, 32);
      expect(PaperWidth.mm80.cols, 48);
      expect(PaperWidth.mm58.mm, 58);
      expect(PaperWidth.mm80.mm, 80);
    });
  });

  group('PrintRow', () {
    test('spacer carries dots and has empty text', () {
      const row = PrintRow.spacer(8);
      expect(row.spacerDots, 8);
      expect(row.text, '');
    });

    test('text rows have defaults and zero spacerDots', () {
      const row = PrintRow('hi');
      expect(row.bold, isFalse);
      expect(row.scale, 1);
      expect(row.align, RowAlign.left);
      expect(row.spacerDots, 0);
    });
  });

  group('Receipt', () {
    final receipt = Receipt(
      storeName: 'Shop',
      printedAt: DateTime(2026, 12, 11),
      items: const [
        ReceiptItem(
          id: '1',
          label: 'Tea',
          unit: 'pcs',
          price: 22,
          qty: 1,
          discountPct: 5,
        ),
      ],
    );

    test('totals with discount', () {
      expect(receipt.subtotal, closeTo(22, 1e-9));
      expect(receipt.total, closeTo(20.9, 1e-9));
      expect(receipt.totalDiscount, closeTo(1.1, 1e-9));
      expect(receipt.hasDiscount, isTrue);
      expect(receipt.isEmpty, isFalse);
      expect(receipt.items.single.hasDiscount, isTrue);
    });
  });

  group('ReceiptLabels', () {
    test('ru defaults', () {
      expect(ReceiptLabels.ru.totalDue, 'ИТОГО К ОПЛАТЕ:');
      expect(ReceiptLabels.ru.currency, 'сум.');
      expect(ReceiptLabels.ru.number, '№');
    });
  });
}
