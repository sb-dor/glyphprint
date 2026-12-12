import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  group('ShopProfile', () {
    test('every field defaults to null', () {
      const p = ShopProfile();
      expect(p.name, isNull);
      expect(p.tagline, isNull);
      expect(p.brands, isNull);
      expect(p.logo, isNull);
      expect(p.topNote, isNull);
      expect(p.bottomNote, isNull);
      expect(p.whatsapp, isNull);
      expect(p.phone, isNull);
      expect(p.instagram, isNull);
      expect(p.address, isNull);
      expect(p.qrLink, isNull);
    });

    test('keeps the given values', () {
      final logo = Bitmap(4, 2);
      final p = ShopProfile(
        name: 'N',
        tagline: 'T',
        brands: 'B',
        logo: logo,
        topNote: 'TN',
        bottomNote: 'BN',
        whatsapp: 'W',
        phone: 'P',
        instagram: 'I',
        address: 'A',
        qrLink: 'https://example.com',
      );
      expect(
        [
          p.name,
          p.tagline,
          p.brands,
          p.topNote,
          p.bottomNote,
          p.whatsapp,
          p.phone,
          p.instagram,
          p.address,
          p.qrLink,
        ],
        ['N', 'T', 'B', 'TN', 'BN', 'W', 'P', 'I', 'A', 'https://example.com'],
      );
      expect(p.logo, same(logo));
    });
  });

  group('Receipt slip fields', () {
    test('default to null', () {
      final r = Receipt(
        storeName: 'S',
        items: const [],
        printedAt: DateTime(2026),
      );
      expect(r.slipNumber, isNull);
      expect(r.seller, isNull);
      expect(r.paymentMethod, isNull);
      expect(r.changeGiven, isNull);
      expect(r.owed, isNull);
      expect(r.owedUntil, isNull);
      expect(r.shop, isNull);
    });

    test('copyWithShop keeps every other field', () {
      const items = [
        ReceiptItem(id: '1', label: 'Tea', unit: 'pcs', price: 2, qty: 3),
      ];
      final at = DateTime(2026, 8, 4, 12, 27);
      final until = DateTime(2026, 9, 1);
      final r = Receipt(
        storeName: 'Store',
        items: items,
        printedAt: at,
        customerCode: 'C1',
        customerName: 'Mansur',
        receiptMessage: 'Msg',
        previousBalance: 1,
        currentBalance: 2,
        cash: 10,
        statusLabel: 'Status',
        slipNumber: 'ЧК-1',
        seller: 'Seller',
        paymentMethod: 'cash',
        changeGiven: 4,
        owed: 5,
        owedUntil: until,
        shop: const ShopProfile(name: 'Old'),
      );
      const shop = ShopProfile(name: 'New');
      final c = r.copyWithShop(shop);
      expect(c.shop, same(shop));
      expect(c.storeName, 'Store');
      expect(c.items, same(items));
      expect(c.printedAt, at);
      expect(c.customerCode, 'C1');
      expect(c.customerName, 'Mansur');
      expect(c.receiptMessage, 'Msg');
      expect(c.previousBalance, 1);
      expect(c.currentBalance, 2);
      expect(c.cash, 10);
      expect(c.statusLabel, 'Status');
      expect(c.slipNumber, 'ЧК-1');
      expect(c.seller, 'Seller');
      expect(c.paymentMethod, 'cash');
      expect(c.changeGiven, 4);
      expect(c.owed, 5);
      expect(c.owedUntil, until);
      expect(r.shop!.name, 'Old');
    });
  });

  group('ReceiptItem.sku', () {
    test('defaults to null and keeps a value', () {
      const a = ReceiptItem(id: '1', label: 'x', unit: 'u', price: 1, qty: 1);
      const b = ReceiptItem(
        id: '1',
        label: 'x',
        unit: 'u',
        price: 1,
        qty: 1,
        sku: 'A-42',
      );
      expect(a.sku, isNull);
      expect(b.sku, 'A-42');
    });
  });

  group('ReceiptLabels slip defaults', () {
    test('Russian defaults', () {
      const l = ReceiptLabels.ru;
      expect(l.slipTitle, 'ТОВАРНЫЙ ЧЕК');
      expect(l.slipNumberLabel, 'Чек №');
      expect(l.timeLabel, 'Время:');
      expect(l.sellerLabel, 'Продавец:');
      expect(l.customerLabel, 'Клиент:');
      expect(l.skuLabel, 'Артикул:');
      expect(l.slipSubtotal, 'Общая сумма:');
      expect(l.slipTotal, 'ИТОГО:');
      expect(l.discountLabel, 'Скидка:');
      expect(l.paymentLabel, 'Оплата:');
      expect(l.changeLabel, 'Сдача:');
      expect(l.owedLabel, 'Долг:');
      expect(l.owedUntilLabel, 'Срок:');
      expect(l.whatsappLabel, 'WhatsApp:');
      expect(l.phoneLabel, 'Телефон:');
      expect(l.instagramLabel, 'Instagram:');
      expect(l.addressLabel, 'Адрес:');
      expect(l.contactWith, 'Связаться с');
      expect(l.thanks, 'СПАСИБО ЗА ПОКУПКУ!');
    });

    test('existing defaults unchanged and overrides apply', () {
      const l = ReceiptLabels(slipTitle: 'SALES SLIP', currency: 'сом.');
      expect(l.slipTitle, 'SALES SLIP');
      expect(l.currency, 'сом.');
      expect(l.date, 'Дата:');
      expect(l.thanks, 'СПАСИБО ЗА ПОКУПКУ!');
    });
  });
}
