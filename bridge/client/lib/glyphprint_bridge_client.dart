/// Prints from a web app (or anywhere else) through the glyphprint bridge.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:http/http.dart' as http;

/// Sends receipt bytes to a printer known to a running glyphprint bridge.
class BridgeTransport implements PrinterTransport {
  /// Creates a transport for the printer called [printer] in the bridge config.
  ///
  /// [token] is the `token` of the same config. [bridge] is where the bridge
  /// listens. [connectTimeout] is generous because Chrome may first ask the
  /// user to allow access to the local network.
  BridgeTransport({
    required this.printer,
    required this.token,
    Uri? bridge,
    this.connectTimeout = const Duration(seconds: 30),
    this.sendTimeout = const Duration(seconds: 60),
    http.Client? client,
  }) : bridge = bridge ?? Uri.parse('http://127.0.0.1:9180'),
       _client = client ?? http.Client();

  /// Printer name from the bridge config.
  final String printer;

  /// Shared secret from the bridge config.
  final String token;

  /// Address of the bridge.
  final Uri bridge;

  /// How long [connect] waits for the bridge.
  final Duration connectTimeout;

  /// How long [send] waits for the bridge. A job that timed out here may still
  /// be printed, so do not repeat it without asking the user.
  final Duration sendTimeout;

  final http.Client _client;
  bool _connected = false;

  @override
  String get displayName => '$printer via ${bridge.authority}';

  @override
  bool get isConnected => _connected;

  Map<String, String> get _headers => {'authorization': 'Bearer $token'};

  /// Checks that the bridge answers, accepts the token and knows [printer].
  /// It does not contact the printer itself; [send] does.
  @override
  Future<void> connect() async {
    if (_connected) return;
    final http.Response response;
    try {
      response = await _client
          .get(bridge.replace(pathSegments: ['health']), headers: _headers)
          .timeout(connectTimeout);
    } catch (e) {
      throw PrinterTransportException(
        PrinterTransportFailure.connectionFailed,
        cause: e,
      );
    }
    // A 404 here means some other server holds the port.
    if (response.statusCode == 404) {
      throw const PrinterTransportException(
        PrinterTransportFailure.connectionFailed,
        cause: 'The server at this address is not a glyphprint bridge',
      );
    }
    _check(response, PrinterTransportFailure.connectionFailed);
    final printers = _json(response)?['printers'];
    if (printers is! List) {
      throw const PrinterTransportException(
        PrinterTransportFailure.connectionFailed,
        cause: 'The server at this address is not a glyphprint bridge',
      );
    }
    if (!printers.contains(printer)) {
      throw PrinterTransportException(
        PrinterTransportFailure.notFound,
        cause: printer,
      );
    }
    _connected = true;
  }

  /// Hands [data] to the bridge, which answers after the printer took it.
  @override
  Future<void> send(Uint8List data) async {
    await connect();
    try {
      final http.Response response;
      try {
        response = await _client
            .post(
              bridge.replace(pathSegments: ['print', printer]),
              headers: {
                ..._headers,
                'content-type': 'application/octet-stream',
              },
              body: data,
            )
            .timeout(sendTimeout);
      } catch (e) {
        throw PrinterTransportException(
          PrinterTransportFailure.sendFailed,
          cause: e,
        );
      }
      _check(response, PrinterTransportFailure.sendFailed);
    } catch (_) {
      _connected = false;
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async => _connected = false;

  void _check(http.Response response, PrinterTransportFailure otherwise) {
    final status = response.statusCode;
    if (status == 200) return;
    final reported = _json(response)?['error'];
    final failure = switch (status) {
      401 || 403 => PrinterTransportFailure.permissionDenied,
      404 => PrinterTransportFailure.notFound,
      _ => PrinterTransportFailure.values.asNameMap()[reported] ?? otherwise,
    };
    throw PrinterTransportException(failure, cause: 'HTTP $status $reported');
  }

  Map<String, Object?>? _json(http.Response response) {
    try {
      final value = jsonDecode(response.body);
      return value is Map<String, Object?> ? value : null;
    } on FormatException {
      return null;
    }
  }
}
