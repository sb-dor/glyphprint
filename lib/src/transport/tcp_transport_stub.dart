import 'dart:typed_data';

import 'printer_transport.dart';
import 'printer_transport_exception.dart';

/// Web stand-in for the TCP transport: browsers have no raw sockets.
///
/// Has the same constructor as the real one so shared code compiles; [connect]
/// and [send] throw `PrinterTransportFailure.unsupportedPlatform`.
class TcpTransport implements PrinterTransport {
  /// Creates a stub. The arguments are stored (they appear in [displayName])
  /// but no connection is ever made.
  TcpTransport({
    required this.host,
    this.port = 9100,
    this.timeout = const Duration(seconds: 5),
    this.sendTimeout = const Duration(seconds: 30),
  });

  /// Printer host name or IP address.
  final String host;

  /// Printer TCP port.
  final int port;

  /// Connect timeout (unused on this platform).
  final Duration timeout;

  /// Send timeout (unused on this platform).
  final Duration sendTimeout;

  @override
  String get displayName => 'TCP $host:$port';

  @override
  bool get isConnected => false;

  @override
  Future<void> connect() async => throw const PrinterTransportException(
    PrinterTransportFailure.unsupportedPlatform,
  );

  @override
  Future<void> send(Uint8List data) async =>
      throw const PrinterTransportException(
        PrinterTransportFailure.unsupportedPlatform,
      );

  @override
  Future<void> disconnect() async {}
}
