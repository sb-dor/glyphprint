import 'dart:convert';
import 'dart:io';

import 'package:glyphprint_bridge/glyphprint_bridge.dart';

const usage = '''
Usage:
  bridge --init [config]   write a new config with a random token
  bridge [config]          run the bridge
The config file defaults to bridge.json.''';

Future<void> main(List<String> args) async {
  final init = args.contains('--init');
  final rest = args.where((a) => a != '--init').toList();
  if (rest.length > 1 || rest.any((a) => a.startsWith('-'))) {
    stderr.writeln(usage);
    exitCode = 64;
    return;
  }
  final file = File(rest.isEmpty ? 'bridge.json' : rest.single);

  if (init) {
    if (file.existsSync()) {
      stderr.writeln('${file.path} already exists, not overwriting it.');
      exitCode = 73;
      return;
    }
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'port': 9180,
        'token': generateToken(),
        'origins': ['http://localhost:8080'],
        'printers': {'front': '192.168.1.50:9100'},
      }),
    );
    if (!Platform.isWindows) Process.runSync('chmod', ['600', file.path]);
    stdout.writeln(
      'Wrote ${file.path}. Put your web app address into "origins" and your '
      'printer into "printers".',
    );
    return;
  }

  final BridgeConfig config;
  try {
    final json = jsonDecode(file.readAsStringSync());
    if (json is! Map<String, Object?>) {
      throw const FormatException('The config must be a JSON object');
    }
    config = BridgeConfig.fromJson(json);
  } on FileSystemException {
    stderr.writeln('No ${file.path}. Create it with: bridge --init');
    exitCode = 66;
    return;
  } on FormatException catch (e) {
    stderr.writeln('${file.path}: ${e.message}');
    exitCode = 65;
    return;
  }

  final server = await BridgeServer.start(
    config,
    log: (line) => stdout.writeln('${DateTime.now().toIso8601String()} $line'),
  );
  stdout.writeln(
    'glyphprint bridge on http://127.0.0.1:${server.port}, '
    'printers: ${config.printers.keys.join(', ')}',
  );
}
