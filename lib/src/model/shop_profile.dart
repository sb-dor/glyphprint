import '../raster/bitmap.dart';

/// The shop's own details printed on a sales slip by `SlipLayout`: logo,
/// name, tagline, notes, contacts and a QR link.
///
/// Every field is optional. A field that is null, blank or only dashes is
/// not printed, and neither is its label.
class ShopProfile {
  /// Creates a shop profile; every field is optional.
  const ShopProfile({
    this.name,
    this.tagline,
    this.brands,
    this.logo,
    this.topNote,
    this.bottomNote,
    this.whatsapp,
    this.phone,
    this.instagram,
    this.address,
    this.qrLink,
  });

  /// Shop name, printed large and bold at the top; not printed when empty.
  final String? name;

  /// Line under the name (for example what the shop sells), bold and
  /// centered; not printed when empty.
  final String? tagline;

  /// Brands line under the tagline, bold and centered; not printed when
  /// empty.
  final String? brands;

  /// Logo printed centered above the name, already reduced to 1 bit by the
  /// app (see [Bitmap.fromRgba]); not printed when null or zero-size.
  final Bitmap? logo;

  /// First note after the totals (for example a reminder to check a part
  /// number); not printed when empty.
  final String? topNote;

  /// Second note after [topNote] (for example the exchange policy); not
  /// printed when empty.
  final String? bottomNote;

  /// WhatsApp number; not printed when empty.
  final String? whatsapp;

  /// Phone number; not printed when empty.
  final String? phone;

  /// Instagram handle; not printed when empty.
  final String? instagram;

  /// Street address; not printed when empty.
  final String? address;

  /// Link encoded as a QR code after the contacts; not printed when empty
  /// or not a valid http/https link.
  final String? qrLink;
}
