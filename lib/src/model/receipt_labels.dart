/// Strings printed on a receipt. Defaults are Russian; pass your own for
/// other languages.
class ReceiptLabels {
  /// Creates a label set; unspecified labels default to Russian.
  const ReceiptLabels({
    this.date = 'Дата:',
    this.number = '№',
    this.name = 'Наименование',
    this.nameShort = 'Наим',
    this.qty = 'Кол-во',
    this.price = 'Цена',
    this.sum = 'Сумма',
    this.subtotal = 'ВСЕГО:',
    this.discountTotal = 'Сумма скидки:',
    this.discount = 'Скидка',
    this.totalDue = 'ИТОГО К ОПЛАТЕ:',
    this.cash = 'НАЛИЧНЫМИ:',
    this.change = 'СДАЧА:',
    this.previousBalance = 'Предыдущий баланс:',
    this.currentBalance = 'Текущий баланс:',
    this.currency = 'сум.',
    this.slipTitle = 'ТОВАРНЫЙ ЧЕК',
    this.slipNumberLabel = 'Чек №',
    this.timeLabel = 'Время:',
    this.sellerLabel = 'Продавец:',
    this.customerLabel = 'Клиент:',
    this.skuLabel = 'Артикул:',
    this.slipSubtotal = 'Общая сумма:',
    this.slipTotal = 'ИТОГО:',
    this.discountLabel = 'Скидка:',
    this.markupLabel = 'Наценка:',
    this.paymentLabel = 'Оплата:',
    this.changeLabel = 'Сдача:',
    this.owedLabel = 'Долг:',
    this.owedUntilLabel = 'Срок:',
    this.whatsappLabel = 'WhatsApp:',
    this.phoneLabel = 'Телефон:',
    this.instagramLabel = 'Instagram:',
    this.addressLabel = 'Адрес:',
    this.contactWith = 'Связаться с',
    this.thanks = 'СПАСИБО ЗА ПОКУПКУ!',
  });

  /// The Russian label set (the default).
  static const ReceiptLabels ru = ReceiptLabels();

  /// Label before the print date.
  final String date;

  /// Row-number column header.
  final String number;

  /// Item name column header (wide paper).
  final String name;

  /// Item name column header (narrow paper).
  final String nameShort;

  /// Quantity column header.
  final String qty;

  /// Price column header.
  final String price;

  /// Amount column header.
  final String sum;

  /// Subtotal line label.
  final String subtotal;

  /// Total discount line label.
  final String discountTotal;

  /// Per-item discount label.
  final String discount;

  /// Total due line label.
  final String totalDue;

  /// Cash tendered line label.
  final String cash;

  /// Change line label.
  final String change;

  /// Previous balance line label.
  final String previousBalance;

  /// Current balance line label.
  final String currentBalance;

  /// Currency suffix.
  final String currency;

  /// Title of a sales slip.
  final String slipTitle;

  /// Label before the slip number.
  final String slipNumberLabel;

  /// Label before the time on a sales slip.
  final String timeLabel;

  /// Label before the seller name.
  final String sellerLabel;

  /// Label before the customer on a sales slip.
  final String customerLabel;

  /// Label before an item's article number.
  final String skuLabel;

  /// Subtotal line label on a sales slip.
  final String slipSubtotal;

  /// Total line label on a sales slip.
  final String slipTotal;

  /// Discount label on a sales slip.
  final String discountLabel;

  /// Markup label on a sales slip, used for an item's markup row and the
  /// markup row of the totals (a negative `discountPct` is a markup).
  final String markupLabel;

  /// Label before the payment method.
  final String paymentLabel;

  /// Change line label on a sales slip.
  final String changeLabel;

  /// Owed amount label on a sales slip.
  final String owedLabel;

  /// Label before the date the owed amount is due.
  final String owedUntilLabel;

  /// Label before the WhatsApp number.
  final String whatsappLabel;

  /// Label before the phone number.
  final String phoneLabel;

  /// Label before the Instagram handle.
  final String instagramLabel;

  /// Label before the address.
  final String addressLabel;

  /// Caption under the QR code, followed by the shop name.
  final String contactWith;

  /// Closing line of a sales slip.
  final String thanks;
}
