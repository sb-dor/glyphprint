import 'dart:math' as math;
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';

/// Kazakh captions. Only `ReceiptLabels.ru` ships with the package; for any
/// other language pass your own strings like this.
const kazakhLabels = ReceiptLabels(
  date: 'Күні:',
  name: 'Атауы',
  nameShort: 'Ат',
  qty: 'Саны',
  price: 'Бағасы',
  sum: 'Сомасы',
  subtotal: 'БАРЛЫҒЫ:',
  discountTotal: 'Жеңілдік сомасы:',
  discount: 'Жеңілдік',
  totalDue: 'ТӨЛЕУГЕ:',
  cash: 'ҚОЛМА-ҚОЛ:',
  change: 'ҚАЙТАРЫМ:',
  currency: 'теңге',
);

/// Uzbek (Latin) captions, with the modifier letters ʻ and ʼ.
const uzbekLabels = ReceiptLabels(
  date: 'Sana:',
  name: 'Nomi',
  nameShort: 'Nom',
  qty: 'Miqdor',
  price: 'Narx',
  sum: 'Summa',
  subtotal: 'JAMI:',
  discountTotal: 'Chegirma summasi:',
  discount: 'Chegirma',
  totalDue: 'TOʻLOV UCHUN:',
  cash: 'NAQD:',
  change: 'QAYTIM:',
  currency: 'soʻm',
);

/// Tajik captions, with the currency `сом.`. Illustrative: have a native
/// speaker check the wording before you use it in production.
const tajikLabels = ReceiptLabels(
  date: 'Сана:',
  name: 'Номгӯй',
  nameShort: 'Ном',
  qty: 'Миқдор',
  price: 'Нарх',
  sum: 'Маблағ',
  subtotal: 'ҲАМАГӢ:',
  discountTotal: 'Маблағи тахфиф:',
  discount: 'Тахфиф',
  totalDue: 'БАРОИ ПАРДОХТ:',
  cash: 'НАҚД:',
  change: 'БАҚИЯ:',
  currency: 'сом.',
);

/// A small sample receipt in the given [language] (`ru`, `kk`, `uz` or `tg`).
Receipt exampleReceipt({String language = 'ru'}) {
  final (store, items) = switch (language) {
    'kk' => (
      'Дүкен «Әлем»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Қант, ұсақ',
          unit: 'кг',
          price: 950,
          qty: 2,
        ),
        ReceiptItem(
          id: '2',
          label: 'Нан',
          unit: 'дана',
          price: 180,
          qty: 3,
          discountPct: 10,
        ),
      ],
    ),
    'uz' => (
      'Doʻkon «Gʻoya»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Oʻrik quritilgan',
          unit: 'kg',
          price: 38000,
          qty: 1.5,
        ),
        ReceiptItem(
          id: '2',
          label: 'Non',
          unit: 'dona',
          price: 4000,
          qty: 3,
          discountPct: 10,
        ),
      ],
    ),
    'tg' => (
      'Мағозаи «Наврӯз»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Ҷуворимакка, хушк',
          unit: 'кг',
          price: 12,
          qty: 2,
        ),
        ReceiptItem(
          id: '2',
          label: 'Нони гандумӣ',
          unit: 'дона',
          price: 5,
          qty: 3,
          discountPct: 10,
        ),
      ],
    ),
    _ => (
      'Магазин «Ёлочка»',
      const [
        ReceiptItem(
          id: '1',
          label: 'Хлеб белый',
          unit: 'шт',
          price: 4000,
          qty: 2,
        ),
        ReceiptItem(
          id: '2',
          label: 'Молоко 3,2%',
          unit: 'л',
          price: 12500,
          qty: 1.5,
          discountPct: 5,
        ),
      ],
    ),
  };
  return Receipt(
    storeName: store,
    items: items,
    printedAt: DateTime(2026, 12, 11, 14, 30),
    cash: language == 'tg' ? 100 : 100000,
  );
}

/// The printer for the example [language].
GlyphPrinter examplePrinter({
  String language = 'ru',
  PaperWidth paper = PaperWidth.mm80,
}) {
  final labels = switch (language) {
    'kk' => kazakhLabels,
    'uz' => uzbekLabels,
    'tg' => tajikLabels,
    _ => ReceiptLabels.ru,
  };
  return GlyphPrinter(paper: paper, labels: labels);
}

/// Renders the example receipt to the bytes a printer would receive.
Uint8List buildExampleReceiptBytes({
  String language = 'ru',
  PaperWidth paper = PaperWidth.mm80,
}) => examplePrinter(
  language: language,
  paper: paper,
).render(exampleReceipt(language: language));

/// Russian captions for the sales slip, with the currency `сом.`.
const slipRuLabels = ReceiptLabels(currency: 'сом.');

/// Uzbek (Latin) captions for the sales slip. Illustrative: have a native
/// speaker check the wording before you use it in production.
const uzbekSlipLabels = ReceiptLabels(
  date: 'Sana:',
  name: 'Nomi',
  nameShort: 'Nom',
  qty: 'Miqdor',
  price: 'Narx',
  sum: 'Summa',
  subtotal: 'JAMI:',
  discountTotal: 'Chegirma summasi:',
  discount: 'Chegirma',
  totalDue: 'TOʻLOV UCHUN:',
  cash: 'NAQD:',
  change: 'QAYTIM:',
  currency: 'soʻm',
  slipTitle: 'SAVDO CHEKI',
  slipNumberLabel: 'Chek №',
  timeLabel: 'Vaqt:',
  sellerLabel: 'Sotuvchi:',
  customerLabel: 'Mijoz:',
  skuLabel: 'Artikul:',
  slipSubtotal: 'Umumiy summa:',
  slipTotal: 'JAMI:',
  discountLabel: 'Chegirma:',
  markupLabel: 'Ustama:',
  paymentLabel: 'Toʻlov:',
  changeLabel: 'Qaytim:',
  owedLabel: 'Qarz:',
  owedUntilLabel: 'Muddat:',
  whatsappLabel: 'WhatsApp:',
  phoneLabel: 'Telefon:',
  instagramLabel: 'Instagram:',
  addressLabel: 'Manzil:',
  contactWith: 'Bogʻlanish:',
  thanks: 'XARIDINGIZ UCHUN RAHMAT!',
);

/// Kazakh captions for the sales slip. Illustrative: the slip captions
/// (`slipTitle` to `thanks`) still need a native speaker's review before
/// you use them in production.
const kazakhSlipLabels = ReceiptLabels(
  date: 'Күні:',
  name: 'Атауы',
  nameShort: 'Ат',
  qty: 'Саны',
  price: 'Бағасы',
  sum: 'Сомасы',
  subtotal: 'БАРЛЫҒЫ:',
  discountTotal: 'Жеңілдік сомасы:',
  discount: 'Жеңілдік',
  totalDue: 'ТӨЛЕУГЕ:',
  cash: 'ҚОЛМА-ҚОЛ:',
  change: 'ҚАЙТАРЫМ:',
  currency: 'теңге',
  // TODO(native review): the slip captions below.
  slipTitle: 'САТУ ЧЕГІ',
  slipNumberLabel: 'Чек №',
  timeLabel: 'Уақыты:',
  sellerLabel: 'Сатушы:',
  customerLabel: 'Клиент:',
  skuLabel: 'Артикул:',
  slipSubtotal: 'Жалпы сома:',
  slipTotal: 'БАРЛЫҒЫ:',
  discountLabel: 'Жеңілдік:',
  markupLabel: 'Үстеме:',
  paymentLabel: 'Төлем:',
  changeLabel: 'Қайтарым:',
  owedLabel: 'Қарыз:',
  owedUntilLabel: 'Мерзімі:',
  whatsappLabel: 'WhatsApp:',
  phoneLabel: 'Телефон:',
  instagramLabel: 'Instagram:',
  addressLabel: 'Мекенжай:',
  contactWith: 'Байланыс:',
  thanks: 'САТЫП АЛҒАНЫҢЫЗҒА РАХМЕТ!',
);

/// Tajik captions for the sales slip. Illustrative: have a native speaker
/// check the wording before you use it in production.
const tajikSlipLabels = ReceiptLabels(
  date: 'Сана:',
  name: 'Номгӯй',
  nameShort: 'Ном',
  qty: 'Миқдор',
  price: 'Нарх',
  sum: 'Маблағ',
  subtotal: 'ҲАМАГӢ:',
  discountTotal: 'Маблағи тахфиф:',
  discount: 'Тахфиф',
  totalDue: 'БАРОИ ПАРДОХТ:',
  cash: 'НАҚД:',
  change: 'БАҚИЯ:',
  currency: 'сом.',
  slipTitle: 'ЧЕКИ МОЛ',
  slipNumberLabel: 'Чек №',
  timeLabel: 'Вақт:',
  sellerLabel: 'Фурӯшанда:',
  customerLabel: 'Мизоҷ:',
  skuLabel: 'Артикул:',
  slipSubtotal: 'Маблағи умумӣ:',
  slipTotal: 'ҲАМАГӢ:',
  discountLabel: 'Тахфиф:',
  markupLabel: 'Иловапулӣ:',
  paymentLabel: 'Пардохт:',
  changeLabel: 'Бақия:',
  owedLabel: 'Қарз:',
  owedUntilLabel: 'Мӯҳлат:',
  whatsappLabel: 'WhatsApp:',
  phoneLabel: 'Телефон:',
  instagramLabel: 'Instagram:',
  addressLabel: 'Суроға:',
  contactWith: 'Тамос бо',
  thanks: 'ТАШАККУР БАРОИ ХАРИД!',
);

/// The captions for a sales slip in [language] (`ru`, `kk`, `uz` or `tg`).
ReceiptLabels slipLabels(String language) => switch (language) {
  'kk' => kazakhSlipLabels,
  'uz' => uzbekSlipLabels,
  'tg' => tajikSlipLabels,
  _ => slipRuLabels,
};

/// A fictional shop's logo drawn in code: a wheel (ring, hub and eight
/// spokes), 112x112 dots, small enough for 58 mm paper.
///
/// An app would normally decode a PNG or JPEG itself and convert the pixels:
///
/// ```dart
/// // `rgba`, `w`, `h` come from your image decoder (for Flutter,
/// // `ui.Image.toByteData(format: ImageByteFormat.rawStraightRgba)`).
/// final logo = Bitmap.fromRgba(w, h, rgba, maxWidth: 384);
/// ```
///
/// glyphprint does not decode image files; it only reduces decoded pixels to
/// one bit.
Bitmap exampleLogo() {
  const size = 112;
  const c = (size - 1) / 2;
  final logo = Bitmap(size, size);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final dx = x - c;
      final dy = y - c;
      final r = math.sqrt(dx * dx + dy * dy);
      final angle = math.atan2(dy, dx);
      // Eight spokes, each about 6 dots wide.
      final off = angle % (math.pi / 4);
      final nearest = math.min(off, math.pi / 4 - off);
      final spoke = r * math.sin(nearest) < 3.2;
      final ring = r >= 44 && r <= 55;
      final hub = r <= 14;
      if (ring || hub || (spoke && r < 44)) logo.set(x, y);
    }
  }
  return logo;
}

/// A fictional shop's sample sales slip in the given [language]. Every name,
/// number and link is made up.
Receipt exampleSlipReceipt({String language = 'ru'}) {
  final printedAt = DateTime(2026, 12, 11, 14, 30);
  const link = 'https://example.com/shop';
  switch (language) {
    case 'kk':
      return Receipt(
        storeName: 'DEMO.AUTO',
        printedAt: printedAt,
        slipNumber: 'ЧК-20261211-000417',
        seller: 'Айгүл Серікқызы',
        paymentMethod: 'қолма-қол',
        items: const [
          ReceiptItem(
            id: '1',
            label: 'Май сүзгісі',
            unit: 'дана',
            price: 2500,
            qty: 2,
            sku: 'OF-1042',
          ),
          ReceiptItem(
            id: '2',
            label: 'Тежегіш табандары, алдыңғы',
            unit: 'дана',
            price: 8900,
            qty: 1,
            discountPct: 10,
          ),
        ],
        shop: ShopProfile(
          name: 'DEMO.AUTO',
          logo: exampleLogo(),
          tagline: 'ЖҮК КӨЛІКТЕРІНЕ ҚОСАЛҚЫ БӨЛШЕКТЕР',
          brands: 'Brand-A, Brand-B, Brand-C',
          topNote: 'Орнатар алдында артикулды тексеріңіз',
          bottomNote: 'Жарамды тауарды 3\u00A0күн ішінде айырбастауға болады',
          whatsapp: '+000 000 00 00 00',
          phone: '+000 000 00 00 00',
          instagram: '@demo_auto',
          address: 'Қала, Үлгі көшесі, 1',
          qrLink: link,
        ),
      );
    case 'tg':
      return Receipt(
        storeName: 'DEMO.AUTO',
        printedAt: printedAt,
        slipNumber: 'ЧК-20261211-000417',
        seller: 'Фарзона Раҳимова',
        paymentMethod: 'нақд',
        items: const [
          ReceiptItem(
            id: '1',
            label: 'Филтри равған',
            unit: 'дона',
            price: 2500,
            qty: 2,
            sku: 'OF-1042',
          ),
          ReceiptItem(
            id: '2',
            label: 'Колодкаҳои тормози пеш',
            unit: 'дона',
            price: 8900,
            qty: 1,
            discountPct: 10,
          ),
        ],
        shop: ShopProfile(
          name: 'DEMO.AUTO',
          logo: exampleLogo(),
          tagline: 'ҚИСМҲОИ ЭҲТИЁТӢ БАРОИ МОШИНҲОИ БОРКАШ',
          brands: 'Brand-A, Brand-B, Brand-C',
          topNote: 'Пеш аз насб артикулро санҷед',
          bottomNote: 'Моли солимро дар давоми 3\u00A0рӯз иваз кардан мумкин',
          whatsapp: '+000 000 00 00 00',
          phone: '+000 000 00 00 00',
          instagram: '@demo_auto',
          address: 'Шаҳр, кӯчаи Намунавӣ, 1',
          qrLink: link,
        ),
      );
    case 'uz':
      return Receipt(
        storeName: 'DEMO.AUTO',
        printedAt: printedAt,
        slipNumber: 'CHK-20261211-000417',
        seller: 'Dilshod Karimov',
        paymentMethod: 'naqd',
        items: const [
          ReceiptItem(
            id: '1',
            label: 'Moy filtri',
            unit: 'dona',
            price: 2500,
            qty: 2,
            sku: 'OF-1042',
          ),
          ReceiptItem(
            id: '2',
            label: 'Old tormoz kolodkalari',
            unit: 'dona',
            price: 8900,
            qty: 1,
            discountPct: 10,
          ),
        ],
        shop: ShopProfile(
          name: 'DEMO.AUTO',
          logo: exampleLogo(),
          tagline: 'YUK MASHINALARI UCHUN EHTIYOT QISMLAR',
          brands: 'Brand-A, Brand-B, Brand-C',
          topNote: 'Oʻrnatishdan oldin artikulni tekshiring',
          bottomNote: 'Yaroqli tovarni 3\u00A0kun ichida almashtirish mumkin',
          whatsapp: '+000 000 00 00 00',
          phone: '+000 000 00 00 00',
          instagram: '@demo_auto',
          address: 'Shahar, Namuna koʻchasi, 1',
          qrLink: link,
        ),
      );
    default:
      return Receipt(
        storeName: 'DEMO.AUTO',
        printedAt: printedAt,
        slipNumber: 'ЧК-20261211-000417',
        seller: 'Иван Петров',
        paymentMethod: 'наличными',
        items: const [
          ReceiptItem(
            id: '1',
            label: 'Масляный фильтр',
            unit: 'шт',
            price: 2500,
            qty: 2,
            sku: 'OF-1042',
          ),
          ReceiptItem(
            id: '2',
            label: 'Колодки тормозные передние',
            unit: 'шт',
            price: 8900,
            qty: 1,
            discountPct: 10,
          ),
        ],
        shop: ShopProfile(
          name: 'DEMO.AUTO',
          logo: exampleLogo(),
          tagline: 'ЗАПЧАСТИ ДЛЯ ГРУЗОВЫХ АВТО',
          brands: 'Brand-A, Brand-B, Brand-C',
          topNote: 'Перед установкой проверьте артикул',
          // A no-break space (U+00A0) keeps «3 дней» on one line.
          bottomNote: 'Обмен исправного товара возможен в течение 3\u00A0дней',
          whatsapp: '+000 000 00 00 00',
          phone: '+000 000 00 00 00',
          instagram: '@demo_auto',
          address: 'Город, ул. Образцовая, 1',
          qrLink: link,
        ),
      );
  }
}

/// The printer for a sales slip in [language].
GlyphPrinter slipPrinter({
  String language = 'ru',
  PaperWidth paper = PaperWidth.mm80,
}) => GlyphPrinter(
  paper: paper,
  layout: const SlipLayout(),
  labels: slipLabels(language),
);

/// Renders the example sales slip to the bytes a printer would receive.
Uint8List buildSlipExampleBytes({
  String language = 'ru',
  PaperWidth paper = PaperWidth.mm80,
}) => slipPrinter(
  language: language,
  paper: paper,
).render(exampleSlipReceipt(language: language));

/// Prints the Russian example on a network printer.
///
/// Replace the address with your printer's; port 9100 is the default.
Future<void> main() async {
  await examplePrinter().print(
    exampleReceipt(),
    via: TcpTransport(host: '192.168.1.100'),
  );
}
