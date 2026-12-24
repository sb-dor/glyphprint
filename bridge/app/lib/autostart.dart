import 'dart:convert';
import 'dart:io';

/// Runs a program, as [Process.run] does.
typedef Run = Future<ProcessResult> Function(
  String command,
  List<String> arguments,
);

/// Starting the app, hidden in the tray, when the user signs in.
class Autostart {
  Autostart({
    required this.executable,
    required this.os,
    required this.environment,
    Run? run,
  }) : _run = run ?? Process.run;

  factory Autostart.forThisApp() => Autostart(
    executable: Platform.resolvedExecutable,
    os: Platform.operatingSystem,
    environment: Platform.environment,
  );

  final String executable;
  final String os;
  final Map<String, String> environment;
  final Run _run;

  static const _label = 'io.github.sbdor.glyphprintBridge';
  static const _key = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const _value = 'GlyphprintBridge';

  String get _command => '"$executable" --hidden';

  /// The login entry on macOS and Linux.
  File get _file => File(
    os == 'macos'
        ? '${environment['HOME']}/Library/LaunchAgents/$_label.plist'
        : '${environment['XDG_CONFIG_HOME'] ?? '${environment['HOME']}/.config'}'
              '/autostart/glyphprint-bridge.desktop',
  );

  String get _content {
    if (os == 'macos') {
      final path = const HtmlEscape(HtmlEscapeMode.element).convert(executable);
      return '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$_label</string>
  <key>ProgramArguments</key>
  <array><string>$path</string><string>--hidden</string></array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
''';
    }
    // Two layers: quoting inside Exec, then the escapes of the file format,
    // which doubles every backslash. "%" would start a field code.
    final exec = executable
        .replaceAllMapped(RegExp(r'["`$\\]'), (m) => '\\${m[0]}')
        .replaceAll(r'\', r'\\')
        .replaceAll('%', '%%');
    return '''
[Desktop Entry]
Type=Application
Name=glyphprint bridge
Exec="$exec" --hidden
Terminal=false
''';
  }

  /// False also when the entry starts a copy of the app from another folder.
  Future<bool> isEnabled() async {
    if (os == 'windows') {
      return _registryHolds(_command);
    }
    return _file.existsSync() && _file.readAsStringSync() == _content;
  }

  /// `reg query` prints in the console code page, which garbles a path with
  /// non-Latin letters; an export is always UTF-16.
  Future<bool> _registryHolds(String command) async {
    final directory = Directory.systemTemp.createTempSync('glyphprint');
    try {
      final file = File('${directory.path}/run.reg');
      final result = await _run('reg', ['export', _key, file.path, '/y']);
      if (result.exitCode != 0) return false;
      final bytes = file.readAsBytesSync();
      final text = String.fromCharCodes([
        for (var i = 0; i + 1 < bytes.length; i += 2)
          bytes[i] | bytes[i + 1] << 8,
      ]);
      final escaped = command.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
      return text.contains('"$_value"="$escaped"');
    } finally {
      directory.deleteSync(recursive: true);
    }
  }

  Future<void> enable() async {
    if (os == 'windows') {
      return _reg([
        'add', _key, '/v', _value, '/t', 'REG_SZ', '/d', _command, '/f', //
      ]);
    }
    _file.parent.createSync(recursive: true);
    _file.writeAsStringSync(_content, flush: true);
  }

  Future<void> disable() async {
    if (os == 'windows') {
      final found = await _run('reg', ['query', _key, '/v', _value]);
      if (found.exitCode == 0) {
        await _reg(['delete', _key, '/v', _value, '/f']);
      }
      return;
    }
    if (_file.existsSync()) _file.deleteSync();
  }

  Future<void> _reg(List<String> arguments) async {
    final result = await _run('reg', arguments);
    if (result.exitCode != 0) {
      throw ProcessException(
        'reg',
        arguments,
        '${result.stderr}',
        result.exitCode,
      );
    }
  }
}
