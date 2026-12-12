import 'receipt_item.dart';
import 'shop_profile.dart';

/// The data of a receipt to print.
class Receipt {
  /// Creates a receipt.
  const Receipt({
    required this.storeName,
    required this.items,
    required this.printedAt,
    this.customerCode,
    this.customerName,
    this.receiptMessage,
    this.previousBalance,
    this.currentBalance,
    this.cash,
    this.statusLabel,
    this.slipNumber,
    this.seller,
    this.paymentMethod,
    this.changeGiven,
    this.owed,
    this.owedUntil,
    this.shop,
  });

  /// Store name printed in the header.
  final String storeName;

  /// Line items.
  final List<ReceiptItem> items;

  /// When the receipt was issued.
  final DateTime printedAt;

  /// Optional customer code; with [customerName] it enables the customer
  /// section printed after the change line.
  ///
  /// Example:
  /// ```
  /// Receipt(
  ///   customerCode: '123456987',
  ///   customerName: 'Mansur',
  ///   previousBalance: 170,
  ///   ...
  /// )
  /// ```
  final String? customerCode;

  /// Optional customer name.
  final String? customerName;

  /// Optional message printed near the end of the receipt.
  ///
  /// `StandardLayout` prints it centered after the customer section and
  /// before [statusLabel], after a separator row; null or empty prints
  /// nothing. `DetailedLayout` does not print it, like the original layout.
  final String? receiptMessage;

  /// Customer balance before this receipt.
  final double? previousBalance;

  /// Customer balance after this receipt.
  final double? currentBalance;

  /// Cash tendered by the customer.
  final double? cash;

  /// Optional status notice printed at the very bottom of the receipt
  /// (for example when the invoice is not confirmed yet).
  final String? statusLabel;

  /// Slip number printed after the slip title by `SlipLayout`; not printed
  /// when empty.
  final String? slipNumber;

  /// Seller name printed by `SlipLayout`; not printed when empty.
  final String? seller;

  /// How the customer paid (for example `наличными`), printed by
  /// `SlipLayout`; not printed when empty.
  final String? paymentMethod;

  /// Change given to the customer, printed by `SlipLayout` when above zero.
  final double? changeGiven;

  /// Amount the customer still owes, printed by `SlipLayout` when above
  /// zero.
  final double? owed;

  /// Date by which [owed] is due, printed by `SlipLayout` with [owed].
  final DateTime? owedUntil;

  /// The shop's logo, name, notes, contacts and QR link for `SlipLayout`;
  /// null prints none of them.
  final ShopProfile? shop;

  /// A copy of this receipt with [shop] as its shop profile and every other
  /// field unchanged.
  Receipt copyWithShop(ShopProfile shop) => Receipt(
    storeName: storeName,
    items: items,
    printedAt: printedAt,
    customerCode: customerCode,
    customerName: customerName,
    receiptMessage: receiptMessage,
    previousBalance: previousBalance,
    currentBalance: currentBalance,
    cash: cash,
    statusLabel: statusLabel,
    slipNumber: slipNumber,
    seller: seller,
    paymentMethod: paymentMethod,
    changeGiven: changeGiven,
    owed: owed,
    owedUntil: owedUntil,
    shop: shop,
  );

  /// Sum of line subtotals, before discounts.
  double get subtotal => items.fold(0, (s, i) => s + i.lineSubtotal);

  /// Sum of line discounts.
  double get totalDiscount => items.fold(0, (s, i) => s + i.lineDiscount);

  /// Amount due: [subtotal] minus [totalDiscount].
  double get total => subtotal - totalDiscount;

  /// Whether any discount applies.
  bool get hasDiscount => totalDiscount > 0;

  /// Whether the receipt has no items.
  bool get isEmpty => items.isEmpty;
}
