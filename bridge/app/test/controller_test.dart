import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint_bridge_app/controller.dart';

Future<int> freePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

void main() {
  late Directory dir;
  late File file;
  late int port;
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('app');
    file = File('${dir.path}/bridge.json');
    port = await freePort();
    file.writeAsStringSync(
      jsonEncode({
        'port': port,
        'token': 't' * 24,
        'adminKey': 'a' * 24,
        'origins': ['http://localhost:8080'],
        'printers': {'front': '192.168.1.50:9100'},
      }),
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<int> health(int port, String token) async {
    final client = HttpClient();
    try {
      final request = await client.get('127.0.0.1', port, '/health');
      request.headers.set('authorization', 'Bearer $token');
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode;
    } finally {
      client.close(force: true);
    }
  }

  Future<BridgeController> started() async {
    final controller = BridgeController(file);
    await controller.start();
    addTearDown(controller.stop);
    return controller;
  }

  test('start runs the bridge', () async {
    final controller = await started();
    expect(controller.running, isTrue);
    expect(await health(port, 't' * 24), 200);
  });

  test('a second start does not report the port as busy', () async {
    final controller = BridgeController(file);
    addTearDown(controller.stop);
    await Future.wait([controller.start(), controller.start()]);
    await controller.start();
    expect(controller.running, isTrue);
    expect(controller.error, isNull);
  });

  test('save applies and stores new settings', () async {
    final controller = await started();
    await controller.save(
      port: port,
      token: 'n' * 24,
      origins: ['https://pos.example.com'],
      printers: {'bar': '10.0.0.7'},
    );
    expect(await health(port, 'n' * 24), 200);
    expect(await health(port, 't' * 24), 401);
    expect(file.readAsStringSync(), contains('10.0.0.7:9100'));
    expect(controller.config!.adminKey, 'a' * 24);
  });

  test('bad settings are rejected and nothing changes', () async {
    final controller = await started();
    final before = file.readAsStringSync();
    await expectLater(
      controller.save(
        port: port,
        token: 'short',
        origins: const [],
        printers: {'front': '10.0.0.7'},
      ),
      throwsFormatException,
    );
    expect(file.readAsStringSync(), before);
    expect(await health(port, 't' * 24), 200);
  });

  test('a new port moves the bridge', () async {
    final controller = await started();
    final next = await freePort();
    await controller.save(
      port: next,
      token: 't' * 24,
      origins: const [],
      printers: {'front': '10.0.0.7'},
    );
    expect(await health(next, 't' * 24), 200);
    await expectLater(health(port, 't' * 24), throwsA(isA<SocketException>()));
  });

  test('a busy new port keeps the old bridge and settings', () async {
    final controller = await started();
    final busy = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(busy.close);
    final before = file.readAsStringSync();
    await expectLater(
      controller.save(
        port: busy.port,
        token: 't' * 24,
        origins: const [],
        printers: {'front': '10.0.0.7'},
      ),
      throwsA(isA<SocketException>()),
    );
    expect(file.readAsStringSync(), before);
    expect(await health(port, 't' * 24), 200);
  });

  test('a busy port at start is reported', () async {
    final busy = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
    addTearDown(busy.close);
    final controller = await started();
    expect(controller.running, isFalse);
    expect(controller.error, isNotNull);
    expect(controller.config, isNotNull);
  });
}
