import 'dart:io';

import 'package:glyphprint_bridge/glyphprint_bridge.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('bridge'));
  tearDown(() => dir.deleteSync(recursive: true));

  File file() => File('${dir.path}/sub/bridge.json');

  test('loadConfig creates the file and its folder on the first run', () async {
    final first = await loadConfig(file());
    expect(file().existsSync(), isTrue);
    final again = await loadConfig(file());
    expect(again.token, first.token);
    expect(again.adminKey, first.adminKey);
    if (!Platform.isWindows) {
      expect(file().statSync().mode & 0x1ff, 0x180); // rw-------
    }
  });

  test('loadConfig adds an admin key to an old config', () async {
    file().parent.createSync();
    file().writeAsStringSync(
      '{"token":"${'a' * 24}","origins":[],'
      '"printers":{"front":"10.0.0.2"}}',
    );
    final config = await loadConfig(file());
    expect(config.adminKey, isNotEmpty);
    expect(file().readAsStringSync(), contains('adminKey'));
  });

  test('loadConfig reports a broken file and leaves it alone', () async {
    file().parent.createSync();
    file().writeAsStringSync('[1]');
    await expectLater(loadConfig(file()), throwsFormatException);
    expect(file().readAsStringSync(), '[1]');
  });

  test('update applies new settings; testPrint reaches the printer', () async {
    final printer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final received = printer.first.then(
      (s) => s.fold<int>(0, (n, chunk) => n + chunk.length),
    );
    final server = await BridgeServer.start(_config(0, '127.0.0.1:1'));
    addTearDown(server.close);
    addTearDown(printer.close);

    server.update(_config(0, '127.0.0.1:${printer.port}'));
    await server.testPrint('front');

    expect(await received, greaterThan(100));
  });

  test('close lets the job in progress print and answer', () async {
    final printer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(printer.close);
    var bytes = 0;
    printer.listen((s) => s.listen((chunk) => bytes += chunk.length));
    final server = await BridgeServer.start(
      _config(0, '127.0.0.1:${printer.port}'),
    );
    final client = HttpClient();
    addTearDown(client.close);
    final request = await client.post('127.0.0.1', server.port, '/print/front');
    request.headers.set('authorization', 'Bearer ${'a' * 24}');
    request.contentLength = 6;
    request.add([1, 2, 3]);
    await request.flush();
    await Future<void>.delayed(const Duration(milliseconds: 200));

    var closed = false;
    final closing = server.close().then((_) => closed = true);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(closed, isFalse);
    request.add([4, 5, 6]);
    final response = await request.close();
    expect(response.statusCode, 200);
    await closing;
    expect(bytes, 6);
  });

  test('testPrint of an unknown printer fails', () async {
    final server = await BridgeServer.start(_config(0, '127.0.0.1:1'));
    addTearDown(server.close);
    await expectLater(server.testPrint('nope'), throwsArgumentError);
  });
}

BridgeConfig _config(int port, String printer) => BridgeConfig(
  port: port,
  token: 'a' * 24,
  origins: const {},
  printers: {'front': PrinterAddress.parse(printer)},
);
