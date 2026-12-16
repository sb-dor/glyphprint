import '../model/receipt.dart';
import '../model/receipt_item.dart';
import '../model/receipt_labels.dart';
import '../model/shop_profile.dart';
import '../paper_width.dart';
import '../print_row.dart';
import '../qr/qr_code.dart';
import '../qr/qr_ecc.dart';
import 'layout_helpers.dart';
import 'receipt_layout.dart';
import 'slip_helpers.dart';

/// The sales slip layout: the shop's logo, a big shop name, tagline and
/// brands, the slip number, date, time and seller, the items, totals and
/// payment, two notes, contacts, a QR code and a thank-you line.
///
/// ```
///             [logo]
///          SHOP.NAME              ← bold, as large as fits (up to 3x)
///  ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО     ← bold, centered
///  Mercedes-Benz, Atego, Actros   ← bold, centered
/// ------------------------------
///          ТОВАРНЫЙ ЧЕК
/// Чек № ЧК-20260804-714080
/// Дата: 04.08.2026
/// Время: 12:27
/// Продавец: Сихатфарм Мухаммадсодик
/// ------------------------------
/// 1. SOF PREMIUM памперс раз 4
///    1 уп x 135,00      135,00 сом.
/// ------------------------------
/// Общая сумма:          135,00 сом.
/// ИТОГО:                135,00 сом.   ← bold, double height
/// Оплата: наличными
/// ------------------------------
/// Перед установкой проверьте артикул
/// ------------------------------
/// Обмен исправного товара возможен в течение 3 дней
/// ------------------------------
/// WhatsApp: +992 870 555 597
/// Телефон: +992 870 555 597
/// Instagram: @taj_truck_
/// Адрес: Душанбе, ул. Айни, 233
///             [QR code]
///      Связаться с SHOP.NAME
/// ------------------------------
///      СПАСИБО ЗА ПОКУПКУ!        ← bold
/// ------------------------------
/// ```
///
/// The shop details come from [Receipt.shop]; when it has no name,
/// [Receipt.storeName] is printed as the shop name. Text values are trimmed and control characters become spaces;
/// a value that is null, blank or only dashes is not printed, nor is its
/// label. A separator is never printed twice in a row, and a slip with no
/// logo, shop name, tagline or brands starts with the title.
///
/// Every text row fits one printed line (`cols ~/ scale` runes): long text
/// is word-wrapped by the layout itself, never cut mid-word by the
/// renderer, and an amount that does not fit next to its label moves to
/// its own row, right-aligned. A word longer than a line is split.
///
/// Each item's quantity row shows the amount before discount (quantity
/// times price), and a discount line follows when one applies, so the item
/// amounts add up to the subtotal row. A negative [ReceiptItem.discountPct]
/// is a markup: its quantity row is followed by a
/// [ReceiptLabels.markupLabel] row with the percentage and a signed amount
/// (`Наценка: 10%      +10,00 сом.`), and when any item has a markup the
/// totals block gets a markup row after the discount row, so the subtotal,
/// discount, markup and total rows add up: amounts are rounded to whole
/// cents per line and summed as integers, and a discount or markup row that
/// rounds to zero is not printed. Returns (negative quantities)
/// print their amounts with a single minus sign. The customer line prints
/// [Receipt.customerName], or [Receipt.customerCode] when there is no name.
///
/// The QR code is printed only for a valid http/https link of at most 256
/// printable ASCII characters; anything else is skipped silently. It has a
/// 2-module quiet zone plus an 8-dot blank spacer above and below.
class SlipLayout implements ReceiptLayout {
  /// Creates the sales slip layout.
  const SlipLayout();

  @override
  List<PrintRow> build(
    Receipt receipt,
    PaperWidth paper,
    ReceiptLabels labels,
  ) {
    validateAmounts(receipt);
    _checkFinite(receipt.changeGiven, 'changeGiven');
    _checkFinite(receipt.owed, 'owed');

    final out = _Rows(paper.cols);
    final shop = receipt.shop ?? const ShopProfile();
    final shopName = cleanText(shop.name) ?? cleanText(receipt.storeName);

    _writeProfile(out, shop, shopName);
    out.separator();
    _writeMeta(out, receipt, labels);
    out.separator();
    for (var i = 0; i < receipt.items.length; i++) {
      _writeItem(out, i + 1, receipt.items[i], labels);
      out.separator();
    }
    _writeTotals(out, receipt, labels);
    out.separator();
    out.wrapped(cleanText(shop.topNote));
    out.separator();
    out.wrapped(cleanText(shop.bottomNote));
    out.separator();
    _writeContacts(out, shop, shopName, paper, labels);
    out.separator();
    out.centeredBold(cleanText(labels.thanks));
    out.separator();
    return out.rows;
  }

  void _writeProfile(_Rows out, ShopProfile shop, String? name) {
    final logo = shop.logo;
    if (logo != null && logo.width > 0 && logo.height > 0) {
      out.add(PrintRow.image(logo));
    }
    if (name != null) {
      final scale = (out.cols ~/ name.runes.length).clamp(1, 3);
      for (final line in wordWrap(name, out.cols ~/ scale)) {
        out.add(
          PrintRow(
            line,
            bold: true,
            scale: scale,
            heightScale: scale < 2 ? 2 : scale,
            align: RowAlign.center,
          ),
        );
      }
    }
    out
      ..wrapped(cleanText(shop.tagline), bold: true, align: RowAlign.center)
      ..wrapped(cleanText(shop.brands), bold: true, align: RowAlign.center);
  }

  void _writeMeta(_Rows out, Receipt receipt, ReceiptLabels labels) {
    final at = receipt.printedAt;
    out
      ..centeredBold(cleanText(labels.slipTitle))
      ..labelled(labels.slipNumberLabel, cleanText(receipt.slipNumber))
      ..labelled(labels.date, formatDay(at))
      ..labelled(labels.timeLabel, formatTime(at))
      ..labelled(labels.sellerLabel, cleanText(receipt.seller))
      ..labelled(
        labels.customerLabel,
        cleanText(receipt.customerName) ?? cleanText(receipt.customerCode),
      );
  }

  void _writeItem(_Rows out, int idx, ReceiptItem item, ReceiptLabels labels) {
    const indent = '   ';
    final width = out.cols - indent.length;
    final unit = cleanText(item.unit);
    final qty = unit == null
        ? '${formatQty(item.qty)} x ${formatMoney(item.price)}'
        : '${formatQty(item.qty)} $unit x ${formatMoney(item.price)}';
    for (final line in wrapHanging(
      '$idx. ',
      cleanText(item.label) ?? '',
      out.cols,
      // Same indent as the quantity and article lines, also for item
      // numbers of two or more digits.
      indent: indent.length,
    )) {
      out.add(PrintRow(line));
    }
    final sku = cleanText(item.sku);
    if (sku != null) {
      for (final line in wordWrap('${labels.skuLabel} $sku', width)) {
        out.add(PrintRow('$indent$line'));
      }
    }
    for (final line in justifyRows(
      qty,
      _cents(moneyToCents(item.lineSubtotal), labels),
      width,
    )) {
      out.add(PrintRow('$indent$line'));
    }
    final discount = _discountCents(item);
    if (discount != 0) {
      final rows = justifyRows(
        '${labels.discountLabel} ${formatQty(item.discountPct!)}%',
        _cents(-discount, labels),
        width,
      );
      for (final line in rows) {
        out.add(PrintRow('$indent$line'));
      }
    }
    final markup = _markupCents(item);
    if (markup != 0) {
      final rows = justifyRows(
        '${labels.markupLabel} ${formatQty(-item.discountPct!)}%',
        _signed(markup, labels),
        width,
      );
      for (final line in rows) {
        out.add(PrintRow('$indent$line'));
      }
    }
  }

  /// The item's discount in whole cents (0 when it has none or it rounds to
  /// nothing); the same number feeds the item row and the totals.
  static int _discountCents(ReceiptItem item) =>
      item.hasDiscount ? moneyToCents(item.lineDiscount) : 0;

  /// The item's markup in whole cents (0 when it has none or it rounds to
  /// nothing).
  static int _markupCents(ReceiptItem item) =>
      item.hasMarkup ? moneyToCents(-item.lineDiscount) : 0;

  void _writeTotals(_Rows out, Receipt receipt, ReceiptLabels labels) {
    // Whole cents, rounded per line and summed as integers, so the rows
    // add up exactly: subtotal - discount + markup = total.
    var subtotal = 0, discount = 0, markup = 0;
    for (final item in receipt.items) {
      subtotal += moneyToCents(item.lineSubtotal);
      discount += _discountCents(item);
      markup += _markupCents(item);
    }
    final total = subtotal - discount + markup;
    out.amount(labels.slipSubtotal, _cents(subtotal, labels));
    if (discount != 0) {
      out.amount(labels.discountLabel, _cents(-discount, labels));
    }
    if (markup != 0) {
      out.amount(labels.markupLabel, _signed(markup, labels));
    }
    out
      ..amount(
        labels.slipTotal,
        _cents(total, labels),
        bold: true,
        heightScale: 2,
      )
      ..labelled(labels.paymentLabel, cleanText(receipt.paymentMethod));

    final change = receipt.changeGiven;
    if (change != null && change > 0) {
      out.amount(labels.changeLabel, _money(change, labels));
    }
    final owed = receipt.owed;
    if (owed != null && owed > 0) {
      out.amount(labels.owedLabel, _money(owed, labels));
      final until = receipt.owedUntil;
      if (until != null) out.labelled(labels.owedUntilLabel, formatDay(until));
    }
  }

  void _writeContacts(
    _Rows out,
    ShopProfile shop,
    String? name,
    PaperWidth paper,
    ReceiptLabels labels,
  ) {
    out
      ..labelled(labels.whatsappLabel, cleanText(shop.whatsapp))
      ..labelled(labels.phoneLabel, cleanText(shop.phone))
      ..labelled(labels.instagramLabel, cleanText(shop.instagram))
      ..labelled(labels.addressLabel, cleanText(shop.address));

    final link = cleanText(shop.qrLink);
    if (link == null || !isValidQrLink(link)) return;
    final qr = QrCode.encode(link, ecc: QrEcc.medium);
    const quietZone = 2;
    for (var moduleSize = 6; moduleSize >= 2; moduleSize--) {
      if ((qr.size + 2 * quietZone) * moduleSize > paper.dots) continue;
      // The 2-module quiet zone is half of what ISO/IEC 18004 asks for; the
      // spacers above and below give the code back some blank margin.
      out
        ..add(const PrintRow.spacer(_qrMarginDots))
        ..add(
          PrintRow.image(
            qr.toBitmap(moduleSize: moduleSize, quietZone: quietZone),
          ),
        )
        ..add(const PrintRow.spacer(_qrMarginDots));
      if (name != null) {
        out.wrapped('${labels.contactWith} $name', align: RowAlign.center);
      }
      return;
    }
  }

  static const _qrMarginDots = 8;

  String _cents(int cents, ReceiptLabels labels) =>
      '${formatCents(cents)} ${labels.currency}';

  /// [cents] with an explicit plus sign when it is positive; the sign is
  /// decided on the rounded amount.
  String _signed(int cents, ReceiptLabels labels) =>
      cents > 0 ? '+${_cents(cents, labels)}' : _cents(cents, labels);

  String _money(double v, ReceiptLabels labels) =>
      '${formatMoney(v)} ${labels.currency}';

  static void _checkFinite(double? v, String name) {
    if (v != null && !v.isFinite) {
      throw ArgumentError.value(v, name, 'Non-finite amount in "$name"');
    }
  }
}

/// The rows of a slip under construction.
class _Rows {
  _Rows(this.cols) : _separator = '-' * cols;

  final int cols;
  final String _separator;
  final rows = <PrintRow>[];

  void add(PrintRow row) => rows.add(row);

  /// A dash separator, unless the slip is still empty or already ends with
  /// one.
  void separator() {
    if (rows.isEmpty || rows.last.text == _separator) return;
    rows.add(PrintRow(_separator));
  }

  /// [text] bold, centered and word-wrapped; nothing when null.
  void centeredBold(String? text) =>
      wrapped(text, bold: true, align: RowAlign.center);

  /// `label value` word-wrapped to [cols]; nothing when [value] is null.
  void labelled(String label, String? value) {
    if (value != null) wrapped('$label $value');
  }

  /// [label] and [value] justified to [cols], split over two rows (value
  /// right-aligned) when they do not fit; every row gets the same style.
  void amount(
    String label,
    String value, {
    bool bold = false,
    int? heightScale,
  }) {
    for (final line in justifyRows(label, value, cols)) {
      rows.add(PrintRow(line, bold: bold, heightScale: heightScale));
    }
  }

  /// [text] word-wrapped to [cols], one row per line; nothing when null.
  void wrapped(
    String? text, {
    bool bold = false,
    RowAlign align = RowAlign.left,
  }) {
    if (text == null) return;
    for (final line in wordWrap(text, cols)) {
      rows.add(PrintRow(line, bold: bold, align: align));
    }
  }
}
