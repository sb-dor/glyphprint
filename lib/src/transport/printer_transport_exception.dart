/// Why a printer could not be reached.
///
/// This is an enum and not a message on purpose. A transport lives in a package
/// with no localization and no idea who is looking at the screen, so it reports
/// *what happened* and the application decides what to say. "Could not connect"
/// covers several situations that need different things from the user: turn the
/// adapter on, grant a permission, pair the printer, move closer, or pick a
/// different device.
enum PrinterTransportFailure {
  /// Bluetooth is switched off at the OS level. Only the user can fix this.
  adapterOff,

  /// The app was never granted permission to scan for or connect to devices.
  permissionDenied,

  /// The saved printer no longer resolves to a real device.
  ///
  /// Routine on some platforms: stored identifiers can be scoped to one app
  /// installation, so reinstalling invalidates saved printers. The UI should
  /// offer "choose again", not just report a failure.
  notFound,

  /// The device resolved but the connection did not complete: out of range,
  /// switched off, or already held by another host.
  connectionFailed,

  /// Connected, but nothing on the device accepts the bytes.
  ///
  /// Thermal printers expose no standard service id, so a transport may look
  /// for any writable characteristic. Finding none means this is some other
  /// piece of hardware that happens to be paired.
  notAPrinter,

  /// The transport cannot run on this platform at all, for example TCP sockets
  /// in a browser.
  unsupportedPlatform,

  /// Reached and written to, but the write did not complete.
  sendFailed,

  /// The configured address (for example a TCP host) is empty or malformed.
  invalidAddress,
}

/// A printer transport failed in a way the app is expected to explain.
///
/// [cause] carries whatever the underlying stack threw, for logs only. It must
/// not be shown to end users, because it is an untranslated platform error.
class PrinterTransportException implements Exception {
  /// Creates an exception for [failure], optionally keeping the original
  /// [cause].
  const PrinterTransportException(this.failure, {this.cause});

  /// What went wrong.
  final PrinterTransportFailure failure;

  /// The underlying error, if any, for diagnostics.
  final Object? cause;

  @override
  String toString() =>
      'PrinterTransportException(${failure.name}${cause == null ? '' : ', cause: $cause'})';
}
