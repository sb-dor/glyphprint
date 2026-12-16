/// Text helpers shared by the receipt layouts. Library-private to
/// `lib/src/layout`; not exported from the package.
library;

import '../model/receipt.dart';

/// Width of the item-name column.
int nameWidth(int cols) => cols >= 40 ? 20 : 12;

/// Width of the quantity column.
int qtyWidth(int cols) => cols >= 40 ? 8 : 6;

/// Width of the price column.
int priceWidth(int cols) => cols >= 40 ? 8 : 6;

/// Width of the amount column: what is left of [cols].
int totalWidth(int cols) =>
    cols - nameWidth(cols) - qtyWidth(cols) - priceWidth(cols);

/// Formats [v] without trailing zeros, rounded to two decimals:
/// `22.0` → `22`, `20.90` → `20.9`.
///
/// Prints `0` for `-0.0` and for values that round to zero (`-0.001`).
/// Throws [ArgumentError] when [v] is NaN or infinite.
String formatAmount(double v) {
  if (!v.isFinite) {
    throw ArgumentError.value(v, 'v', 'Amount must be finite');
  }
  if (v == v.truncateToDouble()) {
    return v == 0 ? '0' : v.toInt().toString();
  }
  final s = v
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return s == '-0' ? '0' : s;
}

/// Largest absolute amount the money helpers accept. Amounts are handled
/// in whole cents, which a double holds exactly up to about 2^46 / 100.
const double maxMoney = 1e13;

/// [v] as whole cents, rounded the way [formatMoney] prints it.
///
/// Throws [ArgumentError] when [v] is NaN or infinite, or when its absolute
/// value is [maxMoney] or more.
int moneyToCents(double v) {
  if (!v.isFinite) {
    throw ArgumentError.value(v, 'v', 'Amount must be finite');
  }
  if (v.abs() >= maxMoney) {
    throw ArgumentError.value(
      v,
      'v',
      'Amount must be below 1e13 in absolute value',
    );
  }
  return int.parse(v.toStringAsFixed(2).replaceFirst('.', ''));
}

/// [cents] with two decimals and a decimal comma: `13500` → `135,00`.
String formatCents(int cents) {
  final abs = cents.abs();
  final frac = (abs % 100).toString().padLeft(2, '0');
  return '${cents < 0 ? '-' : ''}${abs ~/ 100},$frac';
}

/// Formats a money amount with two decimals and a decimal comma:
/// `135.0` → `135,00`, `20.9` → `20,90`.
///
/// Prints `0,00` for `-0.0` and for negative values that round to zero.
/// Throws [ArgumentError] when [v] is NaN or infinite, or when its absolute
/// value is 1e13 or more (beyond that whole cents are no longer exact in a
/// double, and from 1e21 `toStringAsFixed` switches to exponent notation).
String formatMoney(double v) => formatCents(moneyToCents(v));

/// Left-aligns [s] in a field of [width] characters, truncating it if it is
/// too long.
String padEnd(String s, int width) =>
    s.length >= width ? s.substring(0, width) : s + ' ' * (width - s.length);

/// Right-aligns [s] in a field of [width] characters. A longer [s] is
/// returned unchanged (not truncated), as in the original layout.
String padStart(String s, int width) =>
    s.length >= width ? s : ' ' * (width - s.length) + s;

/// A row indented to the quantity column: [label] on the left, [value]
/// right-aligned to the end of the line.
///
/// On narrow paper a large value may not fit with the full indent; the indent
/// is then shrunk just enough to keep label and value on one line with at
/// least [minGap] spaces between them.
String qtyRow(String label, String value, int cols, {int minGap = 1}) {
  final nw = nameWidth(cols);
  final remaining = cols - nw;
  final gap = remaining - label.length - value.length;
  if (gap >= minGap) return ' ' * nw + label + ' ' * gap + value;
  final indent = (cols - label.length - value.length - minGap).clamp(0, nw);
  final spacer = cols - indent - label.length - value.length;
  if (spacer < minGap) return '$label ${' ' * (minGap - 1)}$value';
  return ' ' * indent + label + ' ' * spacer + value;
}

/// Item row 2: [nameWidth] spaces, then [qty], [price] and [total]
/// right-aligned in their columns.
///
/// When a value is wider than its column the row would exceed [cols] and the
/// renderer would wrap it mid-number; the indent is then shrunk just enough
/// to fit (as in [qtyRow]). If the row does not fit even without an indent,
/// the full indent is kept and the renderer wraps it.
String itemAmountsRow(String qty, String price, String total, int cols) {
  final nw = nameWidth(cols);
  final body =
      padStart(qty, qtyWidth(cols)) +
      padStart(price, priceWidth(cols)) +
      padStart(total, totalWidth(cols));
  final indent = nw + body.length <= cols || body.length > cols
      ? nw
      : cols - body.length;
  return ' ' * indent + body;
}

/// Column header: `№  name`, quantity, price and [sumLabel] columns.
String columnHeader(
  int cols, {
  required String number,
  required String name,
  required String qty,
  required String price,
  required String sumLabel,
}) =>
    padEnd('$number  $name', nameWidth(cols)) +
    padStart(qty, qtyWidth(cols)) +
    padStart(price, priceWidth(cols)) +
    padStart(sumLabel, totalWidth(cols));

/// Formats [dt] as `dd.MM.yy HH:mm`.
String formatDate(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(dt.day)}.${two(dt.month)}.${two(dt.year % 100)} '
      '${two(dt.hour)}:${two(dt.minute)}';
}

/// Throws [ArgumentError] when an amount in [receipt] is not finite. Item
/// errors name the item label; receipt errors name the field.
void validateAmounts(Receipt receipt) {
  for (final item in receipt.items) {
    final pct = item.discountPct;
    if (!item.price.isFinite ||
        !item.qty.isFinite ||
        (pct != null && !pct.isFinite) ||
        !item.lineSubtotal.isFinite ||
        !item.lineTotal.isFinite) {
      throw ArgumentError('Non-finite amount in item "${item.label}"');
    }
  }
  void check(double? v, String name) {
    if (v != null && !v.isFinite) {
      throw ArgumentError.value(v, name, 'Non-finite amount in "$name"');
    }
  }

  check(receipt.cash, 'cash');
  check(receipt.previousBalance, 'previousBalance');
  check(receipt.currentBalance, 'currentBalance');
}
