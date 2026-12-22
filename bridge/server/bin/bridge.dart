import 'dart:convert';
import 'dart:io';

import 'package:glyphprint_bridge/glyphprint_bridge.dart';

const usage = '''
Usage:
  bridge [config]              run the bridge
  bridge --settings [config]   run it and open the settings page
  bridge --init [config]       only write a new config
The config file defaults to bridge.json and is created on the first run.''';

Future<void> main(List<String> args) async {
  final flags = args.where((a) => a.startsWith('-')).toSet();
  final rest = args.where((a) => !a.startsWith('-')).toList();
  if (rest.length > 1 ||
      flags.difference({'--init', '--settings'}).isNotEmpty) {
    stderr.writeln(usage);
    exitCode = 64;
    return;
  }
  final file = File(rest.isEmpty ? 'bridge.json' : rest.single);

  final firstRun = !file.existsSync();
  if (flags.contains('--init')) {
    if (!firstRun) {
      stderr.writeln('${file.path} already exists, not overwriting it.');
      exitCode = 73;
      return;
    }
    await write(file, defaultConfig());
    stdout.writeln('Wrote ${file.path}.');
    return;
  }

  final BridgeConfig config;
  try {
    if (firstRun) await write(file, defaultConfig());
    var json = jsonDecode(file.readAsStringSync());
    if (json is! Map<String, Object?>) {
      throw const FormatException('The config must be a JSON object');
    }
    if (json['adminKey'] == null) {
      // A config from before the settings page.
      json = {...json, 'adminKey': generateToken()};
      BridgeConfig.fromJson(json);
      await write(file, json);
    }
    config = BridgeConfig.fromJson(json);
  } on FileSystemException catch (e) {
    stderr.writeln('${file.path}: ${e.message}');
    exitCode = 66;
    return;
  } on FormatException catch (e) {
    stderr.writeln('${file.path}: ${e.message}');
    exitCode = 65;
    return;
  }

  final BridgeServer server;
  try {
    server = await BridgeServer.start(
      config,
      log: (line) =>
          stdout.writeln('${DateTime.now().toIso8601String()} $line'),
      onSave: (json) => write(file, json),
    );
  } on SocketException catch (e) {
    stderr.writeln(
      'Cannot listen on port ${config.port}: ${e.message}. Is the bridge '
      'already running? Otherwise change "port" in ${file.path}.',
    );
    exitCode = 69;
    return;
  }

  final settings =
      'http://127.0.0.1:${server.port}/settings#${config.adminKey}';
  stdout.writeln(
    'glyphprint bridge on http://127.0.0.1:${server.port}, '
    'printers: ${config.printers.keys.join(', ')}',
  );
  if (config.adminKey.isEmpty) return;
  // The link holds the admin key, so it does not go into log files.
  stdout.writeln(
    stdout.hasTerminal
        ? 'Settings: $settings'
        : 'Settings: run with --settings to open the page.',
  );
  if (firstRun || flags.contains('--settings')) await openBrowser(settings);
}

/// Replaces [file] in one step, readable by its owner only.
Future<void> write(File file, Map<String, Object?> json) async {
  final next = File('${file.path}.new');
  next.writeAsStringSync('', flush: true);
  if (!Platform.isWindows) Process.runSync('chmod', ['600', next.path]);
  next.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(json),
    flush: true,
  );
  next.renameSync(file.path);
}

/// Best effort: the address is printed as well.
Future<void> openBrowser(String url) async {
  final (command, arguments) = Platform.isWindows
      ? ('rundll32', ['url.dll,FileProtocolHandler', url])
      : (Platform.isMacOS ? 'open' : 'xdg-open', [url]);
  try {
    await Process.run(command, arguments);
  } on ProcessException {
    // No browser to open, for example on a server without a desktop.
  }
}
