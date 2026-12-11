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
}
