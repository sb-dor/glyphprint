/// A local HTTP server that forwards print jobs from a web app to network
/// printers.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';

import 'src/settings_page.dart';

/// Printable ASCII without spaces: what an HTTP header can carry.
final RegExp _validSecret = RegExp(r'^[\x21-\x7E]{24,}$');

final RegExp _validHost = RegExp(r'^[a-zA-Z0-9.\-_]+$');

/// Where a printer is on the network.
class PrinterAddress {
  /// Creates an address.
  const PrinterAddress(this.host, this.port);

  /// Reads `host` or `host:port`; the port defaults to 9100.
  factory PrinterAddress.parse(String text) {
    final parts = text.split(':');
    final port = parts.length == 2 ? int.tryParse(parts[1]) : 9100;
    if (parts.length > 2 ||
        !_validHost.hasMatch(parts[0]) ||
        !_validPort(port)) {
      throw FormatException('Bad printer address "$text", use host:port');
    }
    return PrinterAddress(parts[0], port!);
  }

  /// Host name or IP address.
  final String host;

  /// TCP port.
  final int port;

  @override
  String toString() => '$host:$port';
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
    this.adminKey = '',
    this.maxJobBytes = 4 * 1024 * 1024,
    this.maxQueueWait = const Duration(seconds: 15),
    this.sendTimeout = const Duration(seconds: 30),
  });

  /// Validates decoded JSON. Throws [FormatException] with what to fix.
  factory BridgeConfig.fromJson(Map<String, Object?> json) {
    final token = json['token'];
    if (token is! String || !_validSecret.hasMatch(token)) {
      throw const FormatException(
        '"token" must be at least 24 Latin letters, digits or symbols, '
        'without spaces',
      );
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
    for (final name in printers.keys) {
      // "." and ".." would be folded away from the request path.
      if (name.trim().isEmpty || name == '.' || name == '..') {
        throw FormatException('Bad printer name "$name"');
      }
    }
    final adminKey = json['adminKey'] ?? '';
    if (adminKey is! String ||
        (adminKey.isNotEmpty && !_validSecret.hasMatch(adminKey)) ||
        adminKey == token) {
      throw const FormatException(
        '"adminKey" must be at least 24 characters and differ from "token"',
      );
    }
    return BridgeConfig(
      token: token,
      adminKey: adminKey,
      port: port,
      origins: origins.cast<String>().toSet(),
      printers: {
        for (final entry in printers.entries)
          entry.key: PrinterAddress.parse('${entry.value}'),
      },
    );
  }

  /// The same settings as the JSON of `bridge.json`.
  Map<String, Object?> toJson() => {
    'port': port,
    'token': token,
    if (adminKey.isNotEmpty) 'adminKey': adminKey,
    'origins': origins.toList(),
    'printers': {
      for (final entry in printers.entries) entry.key: '${entry.value}',
    },
  };

  /// Secret that opens the settings page; empty turns the page off.
  final String adminKey;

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

/// The settings written on the first run, with new random secrets.
Map<String, Object?> defaultConfig() => {
  'port': 9180,
  'token': generateToken(),
  'adminKey': generateToken(),
  'origins': ['http://localhost:8080'],
  'printers': {'front': '192.168.1.50:9100'},
};

/// `Host` header values that mean "this computer" for a bridge on [port].
Set<String> allowedHosts(int port) => {
  for (final host in ['127.0.0.1', 'localhost', '[::1]']) ...[
    '$host:$port',
    // Clients leave the default HTTP port out of the header.
    if (port == 80) host,
  ],
};

/// Reads the settings from [file], writing new ones on the first run. Throws
/// [FormatException] for a broken file, which is left as it is.
Future<BridgeConfig> loadConfig(File file) async {
  if (!file.existsSync()) await writeConfig(file, defaultConfig());
  var json = jsonDecode(file.readAsStringSync());
  if (json is! Map<String, Object?>) {
    throw const FormatException('The config must be a JSON object');
  }
  if (json['adminKey'] == null) {
    // A config from before the settings page.
    json = {...json, 'adminKey': generateToken()};
    BridgeConfig.fromJson(json);
    await writeConfig(file, json);
  }
  return BridgeConfig.fromJson(json);
}

/// Replaces [file] in one step, readable by its owner only.
Future<void> writeConfig(File file, Map<String, Object?> json) async {
  file.parent.createSync(recursive: true);
  final next = File('${file.path}.new');
  next.writeAsStringSync('', flush: true);
  if (!Platform.isWindows) Process.runSync('chmod', ['600', next.path]);
  next.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(json),
    flush: true,
  );
  next.renameSync(file.path);
}

/// The running bridge.
///
/// It listens on the loopback address only, so just programs on this computer
/// can reach it. Web pages on it are limited by the origin list and the token.
class BridgeServer {
  BridgeServer._(this._config, this._server, this._log, this._onSave) {
    _server.listen((request) {
      final handling = _serve(request);
      _active.add(handling);
      unawaited(handling.whenComplete(() => _active.remove(handling)));
    });
  }

  /// Binds the port and starts serving. The settings page is served only when
  /// [onSave], which stores changed settings, and an admin key are given.
  static Future<BridgeServer> start(
    BridgeConfig config, {
    void Function(String line)? log,
    Future<void> Function(Map<String, Object?> json)? onSave,
  }) async => BridgeServer._(
    config,
    await HttpServer.bind(InternetAddress.loopbackIPv4, config.port),
    log ?? (_) {},
    onSave,
  );

  /// The settings in use.
  BridgeConfig get config => _config;
  BridgeConfig _config;

  final Future<void> Function(Map<String, Object?>)? _onSave;

  final HttpServer _server;
  final void Function(String) _log;
  final Map<String, TcpTransport> _transports = {};
  final Set<Future<void>> _active = {};

  /// Shared by all servers of the process: after a change of port, jobs of
  /// the old and the new one still go to a printer one at a time.
  static final Map<String, Future<void>> _queues = {};

  /// Actual listening port.
  int get port => _server.port;

  /// Actual listening address.
  InternetAddress get address => _server.address;

  /// Replaces the settings without restarting. A changed port takes effect
  /// only in a new server.
  void update(BridgeConfig config) => _config = BridgeConfig(
    token: config.token,
    adminKey: config.adminKey,
    origins: config.origins,
    printers: config.printers,
    port: config.port,
    maxJobBytes: config.maxJobBytes,
    maxQueueWait: config.maxQueueWait,
    sendTimeout: config.sendTimeout,
  );

  /// Prints a test slip on the printer called [name], after the jobs already
  /// queued for it. Throws [PrinterTransportException] if it cannot.
  Future<void> testPrint(String name) async {
    final printer = config.printers[name];
    if (printer == null) {
      throw ArgumentError.value(name, 'name', 'No such printer');
    }
    if (!await _print(printer, _testSlip(name))) {
      throw const PrinterTransportException(
        PrinterTransportFailure.sendFailed,
        cause: 'The printer is busy',
      );
    }
  }

  /// Stops taking connections, then waits for the jobs already accepted: a
  /// print cut off here would look failed and be sent again.
  Future<void> close() async {
    await _server.close();
    await Future.wait([..._active, ..._queues.values]).timeout(
      config.maxQueueWait + config.sendTimeout,
      onTimeout: () => const [],
    );
    await _server.close(force: true);
  }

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
    final segments = request.uri.pathSegments;
    if (segments.isNotEmpty && segments.first == 'settings') {
      return _settings(request, segments.sublist(1), origin);
    }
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

    final body = await _readBody(request, config.maxJobBytes);
    if (body == null) {
      return _reply(response, HttpStatus.requestEntityTooLarge, {
        'error': 'sendFailed',
      });
    }
    return _printAndReply(response, path[1], printer, body);
  }

  Future<int> _printAndReply(
    HttpResponse response,
    String name,
    PrinterAddress printer,
    Uint8List body,
  ) async {
    try {
      if (!await _print(printer, body)) {
        return await _reply(response, HttpStatus.serviceUnavailable, {
          'error': 'sendFailed',
        });
      }
    } on PrinterTransportException catch (e) {
      _log('printer $name: $e');
      return _reply(response, HttpStatus.badGateway, {'error': e.failure.name});
    }
    return _reply(response, HttpStatus.ok, {'ok': true});
  }

  /// The settings page and its API. Only the page itself may call them, with
  /// the admin key; no CORS header is ever sent.
  Future<int> _settings(
    HttpRequest request,
    List<String> path,
    String? origin,
  ) async {
    final response = request.response;
    final save = _onSave;
    if (save == null || config.adminKey.isEmpty) {
      return _refuse(request, HttpStatus.notFound, 'notFound');
    }
    if (origin != null &&
        !allowedHosts(port).any((host) => origin == 'http://$host')) {
      return _refuse(request, HttpStatus.forbidden, 'origin');
    }
    response.headers
      ..set('cache-control', 'no-store')
      ..set('x-content-type-options', 'nosniff')
      ..set('x-frame-options', 'DENY')
      ..set('referrer-policy', 'no-referrer');

    if (request.method == 'GET' && path.isEmpty) {
      response.headers
        ..contentType = ContentType.html
        ..set(
          'content-security-policy',
          "default-src 'none'; style-src 'unsafe-inline'; "
              "script-src 'unsafe-inline'; connect-src 'self'; "
              "frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
        );
      response.write(settingsPage);
      await response.close();
      return HttpStatus.ok;
    }

    final auth = request.headers.value(HttpHeaders.authorizationHeader);
    if (!_sameSecret(auth ?? '', 'Bearer ${config.adminKey}')) {
      return _refuse(request, HttpStatus.unauthorized, 'token');
    }

    if (path.length == 1 && path[0] == 'config') {
      if (request.method == 'GET') {
        return _reply(response, HttpStatus.ok, {
          ...config.toJson()..remove('adminKey'),
          'revision': _revision,
        });
      }
      if (request.method == 'PUT') return _save(request, save);
    }
    if (request.method == 'POST' && path.length == 2 && path[0] == 'test') {
      final printer = config.printers[path[1]];
      if (printer != null) {
        return _printAndReply(response, path[1], printer, _testSlip(path[1]));
      }
    }
    return _refuse(request, HttpStatus.notFound, 'notFound');
  }

  /// Changes with every change of the settings.
  String get _revision => '${jsonEncode(config.toJson()).hashCode}';

  Future<int> _save(
    HttpRequest request,
    Future<void> Function(Map<String, Object?>) save,
  ) async {
    final response = request.response;
    if (request.headers.contentType?.mimeType != ContentType.json.mimeType) {
      return _refuse(request, HttpStatus.unsupportedMediaType, 'contentType');
    }
    final body = await _readBody(request, 64 * 1024);
    final BridgeConfig next;
    try {
      final json = body == null ? null : jsonDecode(utf8.decode(body));
      if (json is! Map<String, Object?>) {
        throw const FormatException('Expected a JSON object');
      }
      // Another tab or an earlier visit must not undo newer changes.
      if (json['revision'] != _revision) {
        return await _reply(response, HttpStatus.conflict, {'error': 'stale'});
      }
      next = BridgeConfig.fromJson({...json, 'adminKey': config.adminKey});
    } on FormatException catch (e) {
      return _reply(response, HttpStatus.badRequest, {
        'error': 'config',
        'message': e.message,
      });
    }
    try {
      await save(next.toJson());
    } on FileSystemException catch (e) {
      _log('cannot save settings: $e');
      return _reply(response, HttpStatus.internalServerError, {
        'error': 'save',
        'message': e.message,
      });
    }
    _config = BridgeConfig(
      token: next.token,
      adminKey: next.adminKey,
      origins: next.origins,
      printers: next.printers,
      port: next.port,
      maxJobBytes: config.maxJobBytes,
      maxQueueWait: config.maxQueueWait,
      sendTimeout: config.sendTimeout,
    );
    _log('settings saved');
    // Port 0 means "any", so there is nothing to move to.
    return _reply(response, HttpStatus.ok, {
      'ok': true,
      'restartNeeded': next.port != 0 && next.port != port,
      'revision': _revision,
    });
  }

  Uint8List _testSlip(String name) {
    final bitmap = RowRenderer(paper: PaperWidth.mm58).render([
      const PrintRow('glyphprint bridge', bold: true, align: RowAlign.center),
      const PrintRow('Проверка печати', align: RowAlign.center),
      PrintRow(name, align: RowAlign.center),
    ]);
    return (BytesBuilder()
          ..add(EscPos.initialize)
          ..add(EscPos.rasterBands(bitmap))
          ..add(EscPos.feed(4))
          ..add(EscPos.cut))
        .takeBytes();
  }

  /// The body, or null if it is over [limit].
  Future<Uint8List?> _readBody(HttpRequest request, int limit) async {
    final body = BytesBuilder(copy: false);
    var tooLarge = request.contentLength > limit;
    // The rest of an oversized body is read and dropped, so that the client
    // gets the answer instead of a broken connection.
    await for (final chunk in request.timeout(const Duration(seconds: 30))) {
      if (tooLarge) continue;
      body.add(chunk);
      tooLarge = body.length > limit;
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
