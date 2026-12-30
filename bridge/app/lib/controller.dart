import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:glyphprint_bridge/glyphprint_bridge.dart';

/// The bridge running inside the app, and its settings file.
class BridgeController extends ChangeNotifier {
  BridgeController(this.file);

  final File file;

  BridgeServer? _server;
  BridgeConfig? _config;

  /// The settings in use; null if the file could not be read.
  BridgeConfig? get config => _server?.config ?? _config;

  bool get running => _server != null;

  /// Why the bridge is not running.
  String? get error => _error;
  String? _error;

  /// The latest log lines, newest first.
  final List<String> log = [];

  Future<void> start() => _starting ??= _start().whenComplete(() {
    _starting = null;
  });
  Future<void>? _starting;

  /// Servers replaced by a change of port, finishing their jobs.
  final Set<Future<void>> _closing = {};

  void _retire(BridgeServer? server) {
    if (server == null) return;
    final done = server.close();
    _closing.add(done);
    unawaited(done.whenComplete(() => _closing.remove(done)));
  }

  Future<void> _start() async {
    if (running) return;
    _error = null;
    try {
      final config = _config = await loadConfig(file);
      _server = await _serve(config);
    } on FormatException catch (e) {
      _error = '${file.path}: ${e.message}';
    } on FileSystemException catch (e) {
      _error = '${file.path}: ${e.message}';
    } on SocketException catch (e) {
      _error = 'port ${_config?.port}: ${e.message}';
    }
    notifyListeners();
  }

  Future<void> stop() async {
    _retire(_server);
    _server = null;
    await Future.wait([..._closing]);
  }

  /// Applies and stores new settings. Throws [FormatException] for bad values
  /// and [SocketException] for a busy port; nothing changes then.
  Future<void> save({
    required int port,
    required String token,
    required List<String> origins,
    required Map<String, String> printers,
  }) async {
    final next = BridgeConfig.fromJson({
      'port': port,
      'token': token,
      'adminKey': config?.adminKey ?? generateToken(),
      'origins': origins,
      'printers': printers,
    });
    final server = _server;
    if (server != null && server.port == next.port) {
      await writeConfig(file, next.toJson());
      server.update(next);
    } else {
      // The new port is taken before the old server is given up.
      final moved = await _serve(next);
      try {
        await writeConfig(file, next.toJson());
      } catch (_) {
        await moved.close();
        rethrow;
      }
      _server = moved;
      _retire(server);
    }
    _config = next;
    _error = null;
    notifyListeners();
  }

  Future<void> testPrint(String name) async => _server!.testPrint(name);

  Future<BridgeServer> _serve(BridgeConfig config) => BridgeServer.start(
    config,
    log: (line) {
      log.insert(
        0,
        '${DateTime.now().toIso8601String().substring(11, 19)} $line',
      );
      if (log.length > 100) log.removeLast();
      notifyListeners();
    },
    onSave: (json) async {
      await writeConfig(file, json);
      // The server applies the settings after this returns.
      Timer.run(_followSettingsPage);
    },
  );

  /// The browser settings page changed something.
  Future<void> _followSettingsPage() async {
    final server = _server;
    if (server == null) return;
    _config = server.config;
    if (server.config.port != server.port) {
      try {
        _server = await _serve(server.config);
        _retire(server);
      } on SocketException catch (e) {
        _error = 'port ${server.config.port}: ${e.message}';
      }
    }
    notifyListeners();
  }
}
