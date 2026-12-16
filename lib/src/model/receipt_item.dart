/// A single line item on a [Receipt].
class ReceiptItem {
  /// Creates a line item.
  const ReceiptItem({
    required this.id,
    required this.label,
    required this.unit,
    required this.price,
    required this.qty,
    this.discountPct,
    this.sku,
  });

  /// Item identifier.
  final String id;

  /// Display name.
  final String label;

  /// Unit of measure.
  final String unit;

  /// Unit price.
  final double price;

  /// Quantity.
  final double qty;

  /// Optional discount in percent.
  final double? discountPct;

  /// Optional article (part) number, printed by `SlipLayout` on its own
  /// line under the item name; not printed when empty.
  final String? sku;

  /// Price times quantity, before discount.
  double get lineSubtotal => price * qty;

  /// Discount amount for this line.
  double get lineDiscount =>
      discountPct != null ? lineSubtotal * discountPct! / 100 : 0;

  /// Line amount after discount.
  double get lineTotal => lineSubtotal - lineDiscount;

  /// Whether a positive discount applies.
  bool get hasDiscount => discountPct != null && discountPct! > 0;

  /// Whether a markup applies: a negative [discountPct] raises the line
  /// amount instead of lowering it.
  bool get hasMarkup => discountPct != null && discountPct! < 0;
}
