import 'dart:io';
import 'dart:typed_data';

import 'printer_transport.dart';
import 'printer_transport_exception.dart';

final RegExp _validHost = RegExp(r'^[a-zA-Z0-9.\-_]+$');

/// Sends bytes to a network printer over a raw TCP socket (port 9100 by
/// default, the de-facto standard for ESC/POS printers).
class TcpTransport implements PrinterTransport {
  /// Creates a transport for [host]:[port]. Nothing is opened until [connect]
  /// or [send].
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

  /// How long to wait for the connection to open.
  final Duration timeout;

  /// How long [send] waits for the written bytes to be flushed, for example
  /// when the printer stops reading. On timeout the socket is dropped.
  final Duration sendTimeout;

  Socket? _socket;
  Future<void>? _connecting;
  Future<void> _sendQueue = Future<void>.value();

  @override
  String get displayName => 'TCP $host:$port';

  @override
  bool get isConnected => _socket != null;

  /// Opens the socket. Does nothing if already connected.
  ///
  /// Throws `PrinterTransportFailure.invalidAddress` for an empty or malformed
  /// host, and `PrinterTransportFailure.connectionFailed` (with the original
  /// error as `cause`) if the socket cannot be opened.
  @override
  Future<void> connect() {
    if (_socket != null) return Future<void>.value();
    // Concurrent callers share one in-flight attempt, so no socket leaks.
    return _connecting ??= _open().whenComplete(() => _connecting = null);
  }

  Future<void> _open() async {
    if (host.isEmpty || !_validHost.hasMatch(host)) {
      throw PrinterTransportException(
        PrinterTransportFailure.invalidAddress,
        cause: host,
      );
    }
    try {
      _socket = await Socket.connect(host, port, timeout: timeout);
    } catch (e) {
      throw PrinterTransportException(
        PrinterTransportFailure.connectionFailed,
        cause: e,
      );
    }
  }

  /// Writes [data] and awaits `flush()`, connecting first if needed.
  ///
  /// A failed write, or a flush that takes longer than [sendTimeout], drops
  /// the socket and throws `PrinterTransportFailure.sendFailed` with the
  /// original error (a `TimeoutException` on timeout) as `cause`.
  @override
  Future<void> send(Uint8List data) {
    // A socket cannot take new data while a flush is pending, so sends run
    // one after another.
    final result = _sendQueue.then((_) => _sendNow(data));
    _sendQueue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _sendNow(Uint8List data) async {
    await connect();
    final socket = _socket;
    if (socket == null) {
      throw const PrinterTransportException(PrinterTransportFailure.sendFailed);
    }
    try {
      socket.add(data);
      await socket.flush().timeout(sendTimeout);
    } catch (e) {
      _socket = null;
      socket.destroy();
      throw PrinterTransportException(
        PrinterTransportFailure.sendFailed,
        cause: e,
      );
    }
  }

  /// Closes the socket. Safe to call when not connected, and twice.
  @override
  Future<void> disconnect() async {
    final socket = _socket;
    _socket = null;
    if (socket == null) return;
    try {
      await socket.close();
      // close() ends only our side. Wait briefly for the printer to end its
      // side, and drop the socket if it does not.
      await socket.drain<void>().timeout(const Duration(seconds: 1));
    } catch (_) {
      // The socket is dropped below either way.
    } finally {
      socket.destroy();
    }
  }
}
