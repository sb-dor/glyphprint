import '../model/receipt.dart';
import '../model/receipt_labels.dart';
import '../paper_width.dart';
import '../print_row.dart';

/// Turns a [Receipt] into the [PrintRow]s to print.
abstract interface class ReceiptLayout {
  /// Builds the rows of [receipt] for [paper], using [labels] for every
  /// printed caption.
  ///
  /// Throws [ArgumentError] when an amount of the receipt is NaN or infinite.
  List<PrintRow> build(Receipt receipt, PaperWidth paper, ReceiptLabels labels);
}
