/// QR error correction level: the share of the symbol that can be damaged
/// and still be read back.
enum QrEcc {
  /// About 7 percent recovery; the most data per symbol.
  low,

  /// About 15 percent recovery; the usual default.
  medium,

  /// About 25 percent recovery.
  quartile,

  /// About 30 percent recovery; the least data per symbol.
  high,
}
