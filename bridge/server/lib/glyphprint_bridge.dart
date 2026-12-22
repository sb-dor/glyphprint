/// A local HTTP server that forwards print jobs from a web app to network
/// printers.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';

/// Where a printer is on the network.
class PrinterAddress {
  /// Creates an address.
  const PrinterAddress(this.host, this.port);

  /// Reads `host` or `host:port`; the port defaults to 9100.
  factory PrinterAddress.parse(String text) {
    final parts = text.split(':');
    final port = parts.length == 2 ? int.tryParse(parts[1]) : 9100;
    if (parts.length > 2 || parts[0].isEmpty || !_validPort(port)) {
      throw FormatException('Bad printer address "$text", use host:port');
    }
    return PrinterAddress(parts[0], port!);
  }

  /// Host name or IP address.
  final String host;

  /// TCP port.
  final int port;
}

bool _validPort(int? port) => port != null && port > 0 && port < 65536;

/// Settings of the bridge, usually read from `bridge.json`.
class BridgeConfig {
  /// Creates a config. [fromJson] also validates.
  const BridgeConfig({
    required this.token,
    required this.origins,
    required this.printers,
    this.port = 9180,
    this.maxJobBytes = 4 * 1024 * 1024,
    this.maxQueueWait = const Duration(seconds: 15),
    this.sendTimeout = const Duration(seconds: 30),
  });

  /// Validates decoded JSON. Throws [FormatException] with what to fix.
  factory BridgeConfig.fromJson(Map<String, Object?> json) {
    final token = json['token'];
    if (token is! String || token.length < 24) {
      throw const FormatException('"token" must be at least 24 characters');
    }
    final port = json['port'] ?? 9180;
    if (port is! int || !_validPort(port)) {
      throw const FormatException('"port" must be between 1 and 65535');
    }
    final origins = json['origins'];
    if (origins is! List) {
      throw const FormatException('"origins" must be a list');
    }
    for (final origin in origins) {
      final uri = origin is String ? Uri.tryParse(origin) : null;
      if (uri == null ||
          !(uri.isScheme('http') || uri.isScheme('https')) ||
          uri.host.isEmpty ||
          uri.origin != origin) {
        throw FormatException(
          'Bad origin "$origin", write it like https://pos.example.com '
          'with no path and no trailing slash',
        );
      }
    }
    final printers = json['printers'];
    if (printers is! Map<String, Object?> || printers.isEmpty) {
      throw const FormatException('"printers" must name at least one printer');
    }
    return BridgeConfig(
      token: token,
      port: port,
      origins: origins.cast<String>().toSet(),
      printers: {
        for (final entry in printers.entries)
          entry.key: PrinterAddress.parse('${entry.value}'),
      },
    );
  }

  /// Secret the web app must send.
  final String token;

  /// Web origins allowed to call the bridge.
  final Set<String> origins;

  /// Printers by the name the web app uses.
  final Map<String, PrinterAddress> printers;

  /// Port to listen on; 0 picks a free one.
  final int port;

  /// Largest accepted job.
  final int maxJobBytes;

  /// A job that waited longer than this behind earlier jobs is not printed.
  /// Together with [sendTimeout] it stays under the client's own timeout, so
  /// nothing prints after the web app was told it failed.
  final Duration maxQueueWait;

  /// How long one job may take to reach the printer.
  final Duration sendTimeout;
}

/// A random token for a new config.
String generateToken() {
  final random = Random.secure();
  return base64Url.encode(List.generate(32, (_) => random.nextInt(256)));
}

/// `Host` header values that mean "this computer" for a bridge on [port].
Set<String> allowedHosts(int port) => {
  for (final host in ['127.0.0.1', 'localhost', '[::1]']) ...[
    '$host:$port',
    // Clients leave the default HTTP port out of the header.
    if (port == 80) host,
  ],
};

/// The running bridge.
///
/// It listens on the loopback address only, so just programs on this computer
/// can reach it. Web pages on it are limited by the origin list and the token.
class BridgeServer {
  BridgeServer._(this.config, this._server, this._log) {
    _server.listen((request) => unawaited(_serve(request)));
  }

  /// Binds the port and starts serving.
  static Future<BridgeServer> start(
    BridgeConfig config, {
    void Function(String line)? log,
  }) async => BridgeServer._(
    config,
    await HttpServer.bind(InternetAddress.loopbackIPv4, config.port),
    log ?? (_) {},
  );

  /// The settings in use.
  final BridgeConfig config;

  final HttpServer _server;
  final void Function(String) _log;
  final Map<String, TcpTransport> _transports = {};
  final Map<String, Future<void>> _queues = {};

  /// Actual listening port.
  int get port => _server.port;

  /// Actual listening address.
  InternetAddress get address => _server.address;

  /// Stops serving.
  Future<void> close() => _server.close(force: true);

  Future<void> _serve(HttpRequest request) async {
    var status = HttpStatus.internalServerError;
    try {
      status = await _handle(request);
    } catch (e) {
      _log('error: $e');
      try {
        request.response.statusCode = status;
        await request.response.close();
      } catch (_) {
        // The client is gone.
      }
    }
    _log('${request.method} ${request.uri.path} $status');
  }

  Future<int> _handle(HttpRequest request) async {
    final response = request.response;
    final host = request.headers.value(HttpHeaders.hostHeader);
    // A website can point its own domain at 127.0.0.1; its Host gives it away.
    if (!allowedHosts(port).contains(host)) {
      return _refuse(request, HttpStatus.forbidden, 'host');
    }

    final origin = request.headers.value('origin');
    if (origin != null) {
      if (!config.origins.contains(origin)) {
        _log('refused origin $origin; add it to "origins" if it is yours');
        return _refuse(request, HttpStatus.forbidden, 'origin');
      }
      response.headers
        ..set('access-control-allow-origin', origin)
        ..set('vary', 'origin');
    }

    if (request.method == 'OPTIONS') {
      response.headers
        ..set('access-control-allow-methods', 'GET, POST')
        ..set('access-control-allow-headers', 'authorization, content-type')
        ..set('access-control-max-age', '600');
      return _reply(response, HttpStatus.noContent);
    }

    final auth = request.headers.value(HttpHeaders.authorizationHeader);
    if (!_sameSecret(auth ?? '', 'Bearer ${config.token}')) {
      return _refuse(request, HttpStatus.unauthorized, 'token');
    }

    final path = request.uri.pathSegments;
    if (request.method == 'GET' && path.length == 1 && path[0] == 'health') {
      return _reply(response, HttpStatus.ok, {
        'ok': true,
        'printers': config.printers.keys.toList(),
      });
    }
    if (request.method != 'POST' || path.length != 2 || path[0] != 'print') {
      return _reply(response, HttpStatus.notFound, {'error': 'notFound'});
    }
    final printer = config.printers[path[1]];
    if (printer == null) {
      return _reply(response, HttpStatus.notFound, {'error': 'notFound'});
    }

    final body = await _readBody(request);
    if (body == null) {
      return _reply(response, HttpStatus.requestEntityTooLarge, {
        'error': 'sendFailed',
      });
    }
    try {
      if (!await _print(printer, body)) {
        return await _reply(response, HttpStatus.serviceUnavailable, {
          'error': 'sendFailed',
        });
      }
    } on PrinterTransportException catch (e) {
      _log('printer ${path[1]}: $e');
      return _reply(response, HttpStatus.badGateway, {'error': e.failure.name});
    }
    return _reply(response, HttpStatus.ok, {'ok': true});
  }

  /// The body, or null if it is over the limit.
  Future<Uint8List?> _readBody(HttpRequest request) async {
    final body = BytesBuilder(copy: false);
    var tooLarge = request.contentLength > config.maxJobBytes;
    // The rest of an oversized body is read and dropped, so that the client
    // gets the answer instead of a broken connection.
    await for (final chunk in request.timeout(const Duration(seconds: 30))) {
      if (tooLarge) continue;
      body.add(chunk);
      tooLarge = body.length > config.maxJobBytes;
    }
    return tooLarge ? null : body.takeBytes();
  }

  /// Prints jobs for one device one after another. False if the job waited
  /// too long and was dropped: the web app may have given up on it, and a
  /// late print next to the cashier's retry would be a duplicate.
  Future<bool> _print(PrinterAddress address, Uint8List data) {
    final device = '${address.host}:${address.port}';
    final transport = _transports.putIfAbsent(
      device,
      () => TcpTransport(
        host: address.host,
        port: address.port,
        sendTimeout: config.sendTimeout,
      ),
    );
    final waiting = Stopwatch()..start();
    final job = (_queues[device] ?? Future<void>.value()).then((_) async {
      if (waiting.elapsed > config.maxQueueWait) return false;
      try {
        await transport.connect();
        await transport.send(data);
      } finally {
        await transport.disconnect();
      }
      return true;
    });
    _queues[device] = job.then((_) {}, onError: (_) {});
    return job;
  }

  /// Answers a request that will not be served and closes its connection.
  /// The unread body is not waited for: a normal reply would keep the
  /// connection open for as long as the sender cares to stay silent.
  Future<int> _refuse(HttpRequest request, int status, String error) async {
    try {
      await request.drain<void>().timeout(const Duration(seconds: 2));
    } on TimeoutException {
      final response = request.response;
      response.statusCode = status;
      response.persistentConnection = false;
      response.contentLength = 0;
      final socket = await response.detachSocket();
      await socket.flush();
      socket.destroy();
      return status;
    }
    return _reply(request.response, status, {'error': error});
  }

  Future<int> _reply(
    HttpResponse response,
    int status, [
    Map<String, Object?>? json,
  ]) async {
    response.statusCode = status;
    if (json != null) {
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(json));
    }
    await response.close();
    return status;
  }
}

/// Compares without returning early at the first different character.
bool _sameSecret(String a, String b) {
  var difference = a.length ^ b.length;
  for (var i = 0; i < a.length; i++) {
    difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i % b.length);
  }
  return difference == 0;
}
