import '../model/receipt.dart';
import '../model/receipt_labels.dart';
import '../paper_width.dart';
import '../print_row.dart';
import 'detailed_layout.dart';
import 'slip_layout.dart';
import 'standard_layout.dart';

/// Turns a [Receipt] into the [PrintRow]s to print.
abstract interface class ReceiptLayout {
  /// Builds the rows of [receipt] for [paper], using [labels] for every
  /// printed caption.
  ///
  /// Throws [ArgumentError] when an amount of the receipt is NaN or infinite.
  List<PrintRow> build(Receipt receipt, PaperWidth paper, ReceiptLabels labels);
}

/// Picks the receipt layout from a template name, such as the `template`
/// field of a receipt-settings record.
///
/// Three separate traps live in this one value:
///
/// * **The template is the layout; the paper width is a different setting**
///   (`80mm` / `58mm`). They are different keys and confusing them prints a
///   correct layout at the wrong width, or the reverse.
/// * **Comparison is case-sensitive.** `Detailed` is not `detailed`, and the
///   backend does not normalise. A case-insensitive match here would silently
///   accept values the server would not.
/// * **`standard` is the fallback**, for an unset value and for one this build
///   has never heard of. The list of templates is live, so a tenant can be
///   pointed at a layout added after this app shipped: printing nothing, or
///   throwing, would take the till out of service over a cosmetic setting.
///
/// `'detailed'` gives [DetailedLayout], `'slip'` gives [SlipLayout];
/// `'standard'`, `null` and anything else give [StandardLayout].
ReceiptLayout layoutFor(String? template) => switch (template) {
  'detailed' => const DetailedLayout(),
  'slip' => const SlipLayout(),
  // `standard`, null, and anything unrecognised.
  _ => const StandardLayout(),
};
