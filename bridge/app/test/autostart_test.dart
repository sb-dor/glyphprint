import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint_bridge_app/autostart.dart';

void main() {
  late Directory home;
  setUp(() => home = Directory.systemTemp.createTempSync('home'));
  tearDown(() => home.deleteSync(recursive: true));

  Autostart make(String os, {String exe = '/Apps/My & Co/bridge'}) =>
      Autostart(os: os, executable: exe, environment: {'HOME': home.path});

  for (final (os, path) in [
    ('macos', 'Library/LaunchAgents/io.github.sbdor.glyphprintBridge.plist'),
    ('linux', '.config/autostart/glyphprint-bridge.desktop'),
  ]) {
    test('$os: enable writes a hidden start, disable removes it', () async {
      final autostart = make(os);
      expect(await autostart.isEnabled(), isFalse);
      await autostart.enable();
      expect(await autostart.isEnabled(), isTrue);
      expect(
        File('${home.path}/$path').readAsStringSync(),
        contains('--hidden'),
      );
      await autostart.disable();
      expect(await autostart.isEnabled(), isFalse);
      await autostart.disable();
    });

    test('$os: an entry for another copy of the app counts as off', () async {
      await make(os).enable();
      expect(await make(os, exe: '/elsewhere/bridge').isEnabled(), isFalse);
    });
  }

  test('macos: the path is escaped in the plist', () async {
    await make('macos').enable();
    final plist = Directory('${home.path}/Library/LaunchAgents')
        .listSync()
        .whereType<File>()
        .single
        .readAsStringSync();
    expect(plist, contains('<string>/Apps/My &amp; Co/bridge</string>'));
  });

  test('windows: reads the Run key in UTF-16, whatever the code page', () async {
    final calls = <List<String>>[];
    String? value;
    final autostart = Autostart(
      os: 'windows',
      executable: r'C:\Users\Иван\b.exe',
      environment: const {},
      run: (command, arguments) async {
        calls.add([command, ...arguments]);
        switch (arguments.first) {
          case 'add':
            value = arguments[arguments.indexOf('/d') + 1];
          case 'delete':
            value = null;
          case 'export':
            final text = value == null
                ? ''
                : '"GlyphprintBridge"="'
                      '${value!.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
            File(arguments[2]).writeAsBytesSync([
              0xff,
              0xfe,
              for (final unit in '$text\r\n'.codeUnits) ...[
                unit & 0xff,
                unit >> 8,
              ],
            ]);
          case 'query':
            return ProcessResult(0, value == null ? 1 : 0, '', '');
        }
        return ProcessResult(0, 0, '', '');
      },
    );
    expect(await autostart.isEnabled(), isFalse);
    await autostart.enable();
    expect(value, r'"C:\Users\Иван\b.exe" --hidden');
    expect(calls.last[2], startsWith(r'HKCU\'));
    expect(await autostart.isEnabled(), isTrue);
    await autostart.disable();
    expect(await autostart.isEnabled(), isFalse);
  });

  test('linux: Exec survives both escaping layers', () async {
    await make('linux', exe: r'/o/a$b\c%d "e"/bridge').enable();
    final entry = File(
      '${home.path}/.config/autostart/glyphprint-bridge.desktop',
    ).readAsStringSync();
    expect(entry, contains(r'Exec="/o/a\\$b\\\\c%%d \\"e\\"/bridge" --hidden'));
  });
}
