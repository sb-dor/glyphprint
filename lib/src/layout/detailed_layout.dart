import '../model/receipt.dart';
import '../model/receipt_item.dart';
import '../model/receipt_labels.dart';
import '../paper_width.dart';
import '../print_row.dart';
import 'layout_helpers.dart';
import 'receipt_layout.dart';

/// The detailed receipt layout: plain store name, dot separators, unit and
/// currency on every item, and a single discount line in the totals.
///
/// ```
///                 StoreName
/// 15.04.26 15:10
/// №  Наименование       Кол-во    Цена       Сумма
/// ................................................
/// 1  Evy baby 4
///                      1 уп. x   135 =    135 сум.
/// ................................................
/// 2  Дафтар
///                          1 x    22 =     22 сум.
/// ................................................
/// ВСЕГО:                                       157
/// Скидка 0.7%:                                  -1
/// ................................................
/// ИТОГО К ОПЛАТЕ:                              156
/// НАЛИЧНЫМИ:                                   156
/// СДАЧА:                                         0
/// ```
///
/// When [Receipt.cash] is set, the cash line prints it and the change line
/// prints `cash - total`. Without it, as in the original layout, the cash line
/// repeats the total and the change line is `0`. The customer section,
/// [Receipt.receiptMessage] and [Receipt.statusLabel] are not printed.
class DetailedLayout implements ReceiptLayout {
  /// Creates the detailed layout.
  const DetailedLayout();

  @override
  List<PrintRow> build(
    Receipt receipt,
    PaperWidth paper,
    ReceiptLabels labels,
  ) {
    validateAmounts(receipt);
    final cols = paper.cols;
    final dots = PrintRow('.' * cols);
    final rows = <PrintRow>[
      PrintRow(receipt.storeName, align: RowAlign.center),
      PrintRow(formatDate(receipt.printedAt)),
      PrintRow(
        columnHeader(
          cols,
          number: labels.number,
          name: labels.name,
          qty: labels.qty,
          price: labels.price,
          sumLabel: labels.sum,
        ),
      ),
      dots,
    ];

    for (var i = 0; i < receipt.items.length; i++) {
      _writeItem(rows, i + 1, receipt.items[i], cols, labels, dots);
    }

    _writeTotals(rows, receipt, cols, labels, dots);
    return rows;
  }

  void _writeItem(
    List<PrintRow> rows,
    int idx,
    ReceiptItem item,
    int cols,
    ReceiptLabels labels,
    PrintRow dots,
  ) {
    final unit = item.unit.isNotEmpty ? ' ${item.unit}.' : '';
    rows
      ..add(PrintRow('$idx  ${item.label}'))
      ..add(
        PrintRow(
          itemAmountsRow(
            '${formatAmount(item.qty)}$unit x',
            '${formatAmount(item.price)} =',
            '${formatAmount(item.lineSubtotal)} ${labels.currency}',
            cols,
          ),
        ),
      )
      ..add(dots);
  }

  void _writeTotals(
    List<PrintRow> rows,
    Receipt receipt,
    int cols,
    ReceiptLabels labels,
    PrintRow dots,
  ) {
    rows.add(
      PrintRow(
        _padRow(labels.subtotal, formatAmount(receipt.subtotal), cols),
        bold: true,
      ),
    );

    if (receipt.hasDiscount) {
      final pct = formatAmount(
        receipt.subtotal > 0
            ? receipt.totalDiscount / receipt.subtotal * 100
            : 0,
      );
      rows.add(
        PrintRow(
          _padRow(
            '${labels.discount} $pct%:',
            '-${formatAmount(receipt.totalDiscount)}',
            cols,
          ),
        ),
      );
    }

    final cash = receipt.cash;
    rows
      ..add(dots)
      ..add(
        PrintRow(
          _padRow(labels.totalDue, formatAmount(receipt.total), cols),
          bold: true,
        ),
      )
      ..add(
        PrintRow(
          _padRow(labels.cash, formatAmount(cash ?? receipt.total), cols),
        ),
      )
      ..add(
        PrintRow(
          _padRow(
            labels.change,
            cash != null ? formatAmount(cash - receipt.total) : '0',
            cols,
          ),
        ),
      );
  }

  /// [left] and [right] with spaces between them to fill [cols] characters
  /// (none when they fill it exactly); a single space when they do not fit.
  String _padRow(String left, String right, int cols) {
    final gap = cols - left.length - right.length;
    if (gap < 0) return '$left $right';
    return '$left${' ' * gap}$right';
  }
}
