import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:glyphprint_bridge/glyphprint_bridge.dart';
import 'package:glyphprint_bridge_client/glyphprint_bridge_client.dart';
import 'package:test/test.dart';

const token = 'test-token-0123456789abcdef';
const origin = 'https://pos.example.com';

/// A printer on a local socket that records each connection's bytes.
class FakePrinter {
  FakePrinter._(this._server) {
    _server.listen((socket) async {
      final bytes = await socket.fold<List<int>>([], (a, b) => a..addAll(b));
      jobs.add(bytes);
      await socket.close();
    });
  }

  static Future<FakePrinter> start() async =>
      FakePrinter._(await ServerSocket.bind(InternetAddress.loopbackIPv4, 0));

  final ServerSocket _server;
  final List<List<int>> jobs = [];
  String get address => '127.0.0.1:${_server.port}';
  Future<void> close() => _server.close();

  Future<void> received(int count) async {
    while (jobs.length < count) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}

void main() {
  late FakePrinter printer;
  late BridgeServer server;
  late HttpClient http;

  setUp(() async {
    printer = await FakePrinter.start();
    server = await BridgeServer.start(
      BridgeConfig(
        port: 0,
        token: token,
        origins: {origin},
        printers: {
          'front': PrinterAddress.parse(printer.address),
          'off': PrinterAddress.parse('127.0.0.1:1'),
        },
        maxJobBytes: 1000,
      ),
    );
    http = HttpClient();
  });

  tearDown(() async {
    http.close(force: true);
    await server.close();
    await printer.close();
  });

  Future<(int, HttpHeaders, String)> request(
    String method,
    String path, {
    String? auth = 'Bearer $token',
    String? from,
    String? host,
    List<int>? body,
  }) async {
    final r = await http.open(method, '127.0.0.1', server.port, path);
    if (auth != null) r.headers.set('authorization', auth);
    if (from != null) r.headers.set('origin', from);
    if (host != null) r.headers.set('host', host);
    if (body != null) r.add(body);
    final response = await r.close();
    final text = await utf8.decodeStream(response);
    return (response.statusCode, response.headers, text);
  }

  test('listens on loopback only', () {
    expect(server.address, InternetAddress.loopbackIPv4);
  });

  test('health lists printer names, not addresses', () async {
    final (status, _, body) = await request('GET', '/health', from: origin);
    expect(status, 200);
    expect(jsonDecode(body), {
      'ok': true,
      'printers': ['front', 'off'],
    });
    expect(body, isNot(contains('127.0.0.1')));
  });

  test('prints the bytes to the named printer', () async {
    final (status, headers, _) = await request(
      'POST',
      '/print/front',
      from: origin,
      body: [1, 2, 3],
    );
    expect(status, 200);
    expect(headers.value('access-control-allow-origin'), origin);
    await printer.received(1);
    expect(printer.jobs.single, [1, 2, 3]);
  });

  test('preflight from an allowed origin succeeds without a token', () async {
    final (status, headers, _) = await request(
      'OPTIONS',
      '/print/front',
      auth: null,
      from: origin,
    );
    expect(status, 204);
    expect(headers.value('access-control-allow-origin'), origin);
    expect(
      headers.value('access-control-allow-headers'),
      contains('authorization'),
    );
  });

  test('another website is refused even with the token', () async {
    for (final method in ['OPTIONS', 'POST']) {
      final (status, headers, _) = await request(
        method,
        '/print/front',
        from: 'https://evil.example',
        body: method == 'POST' ? [1] : null,
      );
      expect(status, 403);
      expect(headers.value('access-control-allow-origin'), isNull);
    }
    expect(printer.jobs, isEmpty);
  });

  test('a foreign Host header is refused (DNS rebinding)', () async {
    final (status, _, _) = await request(
      'GET',
      '/health',
      host: 'evil.example:${server.port}',
    );
    expect(status, 403);
  });

  test('a missing or wrong token is refused', () async {
    for (final auth in [null, 'Bearer wrong', token]) {
      final (status, _, _) = await request(
        'POST',
        '/print/front',
        auth: auth,
        from: origin,
        body: [1],
      );
      expect(status, 401);
    }
    expect(printer.jobs, isEmpty);
  });

  test('unknown printer and unknown path are 404', () async {
    expect((await request('POST', '/print/nope', body: [1])).$1, 404);
    expect((await request('GET', '/print/front')).$1, 404);
    expect((await request('GET', '/')).$1, 404);
  });

  test('a job over the limit is refused', () async {
    final (status, _, _) = await request(
      'POST',
      '/print/front',
      body: Uint8List(1001),
    );
    expect(status, 413);
    expect(printer.jobs, isEmpty);
  });

  test('an unreachable printer is reported', () async {
    final (status, _, body) = await request('POST', '/print/off', body: [1]);
    expect(status, 502);
    expect(jsonDecode(body), {'error': 'connectionFailed'});
  });

  test('simultaneous jobs do not mix', () async {
    await Future.wait([
      for (var i = 1; i <= 5; i++)
        request('POST', '/print/front', body: List.filled(500, i)),
    ]);
    await printer.received(5);
    for (final job in printer.jobs) {
      expect(job, hasLength(500));
      expect(job.toSet(), hasLength(1));
    }
  });

  test('BridgeTransport prints a real receipt end to end', () async {
    final transport = BridgeTransport(
      printer: 'front',
      token: token,
      bridge: Uri.parse('http://127.0.0.1:${server.port}'),
    );
    await transport.connect();
    await transport.send(Uint8List.fromList([9, 8, 7]));
    await transport.disconnect();
    await printer.received(1);
    expect(printer.jobs.single, [9, 8, 7]);
  });

  test(
    'a job that waited too long behind a stalled printer is dropped',
    () async {
      // Accepts connections and never reads, like a printer out of paper.
      final stalled = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      var connections = 0;
      final held = <Socket>[];
      stalled.listen((socket) {
        connections++;
        held.add(socket);
      });
      final address = PrinterAddress('127.0.0.1', stalled.port);
      final bridge = await BridgeServer.start(
        BridgeConfig(
          port: 0,
          token: token,
          origins: const {},
          // Two names for one device share one queue.
          printers: {'kitchen': address, 'bar': address},
          maxJobBytes: 32 * 1024 * 1024,
          maxQueueWait: const Duration(milliseconds: 100),
          sendTimeout: const Duration(seconds: 1),
        ),
      );
      Future<int> post(String name, int size) async {
        final r = await http.open(
          'POST',
          '127.0.0.1',
          bridge.port,
          '/print/$name',
        );
        r.headers.set('authorization', 'Bearer $token');
        r.add(Uint8List(size));
        final response = await r.close();
        await response.drain<void>();
        return response.statusCode;
      }

      final first = post('kitchen', 16 * 1024 * 1024);
      while (connections == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      final second = post('bar', 1);
      expect(await first, 502);
      expect(await second, 503);
      expect(connections, 1);
      for (final socket in held) {
        socket.destroy();
      }
      await bridge.close();
      await stalled.close();
    },
  );

  test('a refused request with an unfinished body is not held open', () async {
    final socket = await Socket.connect('127.0.0.1', server.port);
    socket.write(
      'POST /print/front HTTP/1.1\r\nHost: 127.0.0.1:${server.port}\r\n'
      'Content-Length: 500000000\r\n\r\nabc',
    );
    final reply = await utf8
        .decodeStream(socket)
        .timeout(const Duration(seconds: 10));
    expect(reply, startsWith('HTTP/1.1 401'));
    socket.destroy();
  });

  test('on port 80 the Host header has no port', () {
    expect(allowedHosts(80), containsAll(['127.0.0.1', 'localhost']));
    expect(allowedHosts(9180), isNot(contains('127.0.0.1')));
  });

  group('config', () {
    Map<String, Object?> json() => {
      'token': token,
      'origins': [origin],
      'printers': {'front': '192.168.1.50'},
    };

    test('has defaults for both ports', () {
      final config = BridgeConfig.fromJson(json());
      expect(config.port, 9180);
      expect(config.printers['front']!.port, 9100);
    });

    test('refuses unsafe or broken settings', () {
      final bad = <Map<String, Object?>>[
        {...json(), 'token': 'short'},
        {...json(), 'token': null},
        {
          ...json(),
          'origins': ['*'],
        },
        {
          ...json(),
          'origins': ['null'],
        },
        {
          ...json(),
          'origins': ['https://'],
        },
        {
          ...json(),
          'origins': ['http:'],
        },
        {
          ...json(),
          'origins': ['https://pos.example.com/'],
        },
        {...json(), 'printers': <String, Object?>{}},
        {
          ...json(),
          'printers': {'front': 'host:notaport'},
        },
        {...json(), 'port': 70000},
      ];
      for (final value in bad) {
        expect(
          () => BridgeConfig.fromJson(value),
          throwsFormatException,
          reason: '$value',
        );
      }
    });
  });
}
