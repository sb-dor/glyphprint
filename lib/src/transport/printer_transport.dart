import 'dart:typed_data';

/// A byte pipe to a printer.
///
/// Deliberately dumb: it knows nothing about receipts, paper widths or ESC/POS.
/// `GlyphPrinter` renders the bytes and hands them here, which is what lets one
/// receipt print over WiFi, Bluetooth or any transport added later.
///
/// Raster receipts are much larger than text ones: a 600-row receipt at 80 mm
/// is about 43 KB. A transport with a small buffer, or a BLE link limited by
/// its MTU, should split the payload with `sendInChunks` rather than writing it
/// in one go.
abstract interface class PrinterTransport {
  /// Human-readable name for display, e.g. `TCP 192.168.1.100:9100`.
  String get displayName;

  /// Whether the link is currently open.
  bool get isConnected;

  /// Opens the link, or throws `PrinterTransportException`.
  Future<void> connect();

  /// Writes [data], and **must not complete until the bytes have actually left
  /// the device**.
  ///
  /// This is a real obligation, not a formality. `GlyphPrinter.print`
  /// disconnects the instant this future completes:
  ///
  /// ```dart
  /// await transport.connect();
  /// await transport.send(bytes);
  /// await transport.disconnect(); // immediately
  /// ```
  ///
  /// A TCP transport satisfies it by awaiting `flush()`. A BLE transport does
  /// not get it for free: a receipt is far larger than one write, so it has to
  /// be chunked to the negotiated MTU, and an unacknowledged write returns
  /// before the radio has sent anything. A transport that returns early has its
  /// link torn down mid-receipt, and the customer is handed half a ticket, with
  /// no error anywhere because every call succeeded.
  ///
  /// If the underlying API cannot acknowledge writes, wait long enough for the
  /// queue to drain before completing.
  ///
  /// Failures are reported as `PrinterTransportException`.
  Future<void> send(Uint8List data);

  /// Closes the link. Must be safe to call when not connected, and twice.
  Future<void> disconnect();
}
