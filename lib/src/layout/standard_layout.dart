import '../model/receipt.dart';
import '../model/receipt_item.dart';
import '../model/receipt_labels.dart';
import '../paper_width.dart';
import '../print_row.dart';
import 'layout_helpers.dart';
import 'receipt_layout.dart';

/// The standard receipt layout: store name large and bold, dash separators,
/// per-item discount rows, and optional customer, message and status
/// sections.
///
/// ```
///           StoreName          ← bold, scale 2, centered
/// Дата: 15.04.26 15:13
/// №  Наименование       Кол-во    Цена       Сумма
/// ------------------------------------------------
/// 1  Трависил
///                          1 x    22 =          22
///                     Скидка -5%(1.1)         20.9
/// ------------------------------------------------
///                     ВСЕГО:                    22
///                     Сумма скидки:            1.1
/// ------------------------------------------------
///                     ИТОГО К ОПЛАТЕ:         20.9
///                     НАЛИЧНЫМИ:                30
///                     СДАЧА:                   9.1
/// ```
class StandardLayout implements ReceiptLayout {
  /// Creates the standard layout.
  const StandardLayout();

  @override
  List<PrintRow> build(
    Receipt receipt,
    PaperWidth paper,
    ReceiptLabels labels,
  ) {
    validateAmounts(receipt);
    final cols = paper.cols;
    final dashes = PrintRow('-' * cols);
    final rows = <PrintRow>[
      const PrintRow.spacer(16), // tiny top margin
      PrintRow(receipt.storeName, bold: true, scale: 2, align: RowAlign.center),
      const PrintRow.spacer(16), // half-height gap between store and date
      PrintRow('${labels.date} ${formatDate(receipt.printedAt)}'),
      PrintRow(
        columnHeader(
          cols,
          number: labels.number,
          name: cols >= 40 ? labels.name : labels.nameShort,
          qty: labels.qty,
          price: labels.price,
          sumLabel: labels.sum,
        ),
      ),
      dashes,
    ];

    for (var i = 0; i < receipt.items.length; i++) {
      _writeItem(rows, i + 1, receipt.items[i], cols, labels, dashes);
    }

    _writeTotals(rows, receipt, cols, labels, dashes);

    if (receipt.customerCode != null || receipt.customerName != null) {
      _writeCustomer(rows, receipt, cols, labels, dashes);
    }

    final message = receipt.receiptMessage;
    if (message != null && message.isNotEmpty) {
      rows
        ..add(dashes)
        ..add(PrintRow(message, align: RowAlign.center));
    }

    final status = receipt.statusLabel;
    if (status != null) {
      rows
        ..add(dashes)
        ..add(PrintRow(status, bold: true, align: RowAlign.center));
    }

    rows.add(const PrintRow.spacer(16)); // tiny bottom margin
    return rows;
  }

  void _writeItem(
    List<PrintRow> rows,
    int idx,
    ReceiptItem item,
    int cols,
    ReceiptLabels labels,
    PrintRow dashes,
  ) {
    rows
      ..add(PrintRow('$idx  ${item.label}', bold: true))
      ..add(
        PrintRow(
          itemAmountsRow(
            '${formatAmount(item.qty)} x',
            '${formatAmount(item.price)} =',
            formatAmount(item.lineSubtotal),
            cols,
          ),
        ),
      );

    if (item.hasDiscount) {
      final pct = formatAmount(item.discountPct!);
      final disc = formatAmount(item.lineDiscount);
      rows.add(
        PrintRow(
          qtyRow(
            '${labels.discount} -$pct%($disc)',
            formatAmount(item.lineTotal),
            cols,
            minGap: cols >= 40 ? 1 : 2,
          ),
        ),
      );
    }

    rows.add(dashes);
  }

  void _writeTotals(
    List<PrintRow> rows,
    Receipt receipt,
    int cols,
    ReceiptLabels labels,
    PrintRow dashes,
  ) {
    if (receipt.hasDiscount) {
      rows
        ..add(
          PrintRow(
            qtyRow(labels.subtotal, formatAmount(receipt.subtotal), cols),
            bold: true,
          ),
        )
        ..add(
          PrintRow(
            qtyRow(
              labels.discountTotal,
              formatAmount(receipt.totalDiscount),
              cols,
            ),
          ),
        )
        ..add(dashes);
    }

    rows.add(
      PrintRow(
        qtyRow(labels.totalDue, formatAmount(receipt.total), cols),
        bold: true,
      ),
    );

    final cash = receipt.cash;
    if (cash != null) {
      rows
        ..add(PrintRow(qtyRow(labels.cash, formatAmount(cash), cols)))
        ..add(
          PrintRow(
            qtyRow(labels.change, formatAmount(cash - receipt.total), cols),
          ),
        );
    }
  }

  void _writeCustomer(
    List<PrintRow> rows,
    Receipt receipt,
    int cols,
    ReceiptLabels labels,
    PrintRow dashes,
  ) {
    final code = receipt.customerCode;
    final name = receipt.customerName;
    // Not truncated: the renderer wraps long lines.
    final line = code != null && name != null ? '$code | $name' : code ?? name!;
    rows
      ..add(dashes)
      ..add(PrintRow(line, bold: true));

    final previous = receipt.previousBalance;
    if (previous != null) {
      rows.add(
        PrintRow(qtyRow(labels.previousBalance, formatAmount(previous), cols)),
      );
    }
    final current = receipt.currentBalance;
    if (current != null) {
      rows.add(
        PrintRow(qtyRow(labels.currentBalance, formatAmount(current), cols)),
      );
    }
  }
}
