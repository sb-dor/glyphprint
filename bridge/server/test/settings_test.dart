import 'dart:convert';
import 'dart:io';

import 'package:glyphprint_bridge/glyphprint_bridge.dart';
import 'package:test/test.dart';

const token = 'test-token-0123456789abcdef';
const adminKey = 'admin-key-0123456789abcdefgh';

void main() {
  late ServerSocket printer;
  late BridgeServer server;
  late HttpClient http;
  final jobs = <List<int>>[];
  final saved = <Map<String, Object?>>[];
  late String revision;

  setUp(() async {
    jobs.clear();
    saved.clear();
    printer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    printer.listen((socket) async {
      jobs.add(await socket.fold<List<int>>([], (a, b) => a..addAll(b)));
      await socket.close();
    });
    server = await BridgeServer.start(
      BridgeConfig(
        port: 0,
        token: token,
        adminKey: adminKey,
        origins: {'https://pos.example.com'},
        printers: {'front': PrinterAddress('127.0.0.1', printer.port)},
        maxJobBytes: 1234567,
      ),
      onSave: (json) async => saved.add(json),
    );
    http = HttpClient();
    final r = await http.get('127.0.0.1', server.port, '/settings/config');
    r.headers.set('authorization', 'Bearer $adminKey');
    final text = await utf8.decodeStream(await r.close());
    revision = (jsonDecode(text) as Map)['revision'] as String;
  });

  tearDown(() async {
    http.close(force: true);
    await server.close();
    await printer.close();
  });

  Future<(int, HttpHeaders, String)> request(
    String method,
    String path, {
    String? key = adminKey,
    String? from,
    String contentType = 'application/json',
    Object? body,
  }) async {
    final r = await http.open(method, '127.0.0.1', server.port, path);
    if (key != null) r.headers.set('authorization', 'Bearer $key');
    if (from != null) r.headers.set('origin', from);
    if (body != null) {
      r.headers.set('content-type', contentType);
      r.add(utf8.encode(jsonEncode(body)));
    }
    final response = await r.close();
    final text = await utf8.decodeStream(response);
    return (response.statusCode, response.headers, text);
  }

  String own() => 'http://127.0.0.1:${server.port}';

  Map<String, Object?> changed() => {
    'port': server.port,
    'revision': revision,
    'token': 'another-token-0123456789abcdef',
    'origins': ['http://localhost:3000'],
    'printers': {'bar': '10.0.0.7:9100'},
  };

  test('the page holds no secrets and cannot be framed', () async {
    final (status, headers, body) = await request(
      'GET',
      '/settings',
      key: null,
    );
    expect(status, 200);
    expect(headers.contentType!.mimeType, 'text/html');
    expect(headers.value('x-frame-options'), 'DENY');
    expect(body, isNot(contains(token)));
    expect(body, isNot(contains(adminKey)));
    expect(body, isNot(contains('pos.example.com')));
  });

  test('the config needs the admin key; the print token is not one', () async {
    for (final key in [null, token, 'wrong']) {
      expect((await request('GET', '/settings/config', key: key)).$1, 401);
      final (status, _, _) = await request(
        'PUT',
        '/settings/config',
        key: key,
        from: own(),
        body: changed(),
      );
      expect(status, 401);
    }
    expect(saved, isEmpty);
  });

  test('other websites cannot reach the settings, even with the key', () async {
    for (final from in ['https://pos.example.com', 'https://evil.example']) {
      final (status, headers, _) = await request(
        'PUT',
        '/settings/config',
        from: from,
        body: changed(),
      );
      expect(status, 403);
      expect(headers.value('access-control-allow-origin'), isNull);
    }
    expect(saved, isEmpty);
  });

  test('reads the config without the admin key in it', () async {
    final (status, headers, body) = await request('GET', '/settings/config');
    expect(status, 200);
    expect(headers.value('cache-control'), 'no-store');
    expect(jsonDecode(body), {
      'port': 0,
      'revision': revision,
      'token': token,
      'origins': ['https://pos.example.com'],
      'printers': {'front': '127.0.0.1:${printer.port}'},
    });
  });

  test('saving applies at once and keeps the admin key', () async {
    final (status, _, body) = await request(
      'PUT',
      '/settings/config',
      from: own(),
      body: {...changed(), 'adminKey': 'x' * 30},
    );
    expect(status, 200);
    final answer = jsonDecode(body) as Map;
    expect(answer['ok'], isTrue);
    expect(answer['restartNeeded'], isFalse);
    expect(answer['revision'], isNot(revision));
    expect(saved.single['adminKey'], adminKey);
    expect(saved.single['printers'], {'bar': '10.0.0.7:9100'});
    expect(server.config.maxJobBytes, 1234567);
    expect(
      (await request('GET', '/health', key: token)).$1,
      401,
      reason: 'the old token stops working',
    );
    final health = await request(
      'GET',
      '/health',
      key: 'another-token-0123456789abcdef',
    );
    expect(jsonDecode(health.$3)['printers'], ['bar']);
  });

  test('a new port asks for a restart', () async {
    final (_, _, body) = await request(
      'PUT',
      '/settings/config',
      from: own(),
      body: {...changed(), 'port': 9555},
    );
    expect(jsonDecode(body)['restartNeeded'], isTrue);
  });

  test('bad values are refused with a reason and nothing is saved', () async {
    final (status, _, body) = await request(
      'PUT',
      '/settings/config',
      from: own(),
      body: {
        ...changed(),
        'printers': {'bar': 'not a host:9100'},
      },
    );
    expect(status, 400);
    expect(jsonDecode(body)['message'], contains('not a host'));
    expect(saved, isEmpty);
    expect(server.config.printers.keys, ['front']);
  });

  test('a stale page cannot undo newer changes', () async {
    Future<int> put() async => (await request(
      'PUT',
      '/settings/config',
      from: own(),
      body: changed(),
    )).$1;
    expect(await put(), 200);
    expect(await put(), 409);
    expect(saved, hasLength(1));
  });

  test('a token that cannot go in a header is refused', () {
    for (final bad in ['токен-токен-токен-токен-токен', 'with space ' * 3]) {
      expect(
        () => BridgeConfig.fromJson({...defaultConfig(), 'token': bad}),
        throwsFormatException,
      );
    }
  });

  test('a failed write is explained and changes nothing', () async {
    final broken = await BridgeServer.start(
      server.config,
      onSave: (_) async => throw const FileSystemException('disk is full'),
    );
    Future<(int, String)> call(String method, [Object? body]) async {
      final r = await http.open(
        method,
        '127.0.0.1',
        broken.port,
        '/settings/config',
      );
      r.headers.set('authorization', 'Bearer $adminKey');
      if (body != null) {
        r.headers.set('content-type', 'application/json');
        r.add(utf8.encode(jsonEncode(body)));
      }
      final response = await r.close();
      return (response.statusCode, await utf8.decodeStream(response));
    }

    final current = jsonDecode((await call('GET')).$2) as Map;
    final (status, body) = await call('PUT', {
      ...changed(),
      'port': 9180,
      'revision': current['revision'],
    });
    expect(status, 500);
    expect(jsonDecode(body)['message'], contains('disk is full'));
    expect(broken.config.printers.keys, ['front']);
    await broken.close();
  });

  test('only JSON is accepted, so a plain form cannot post', () async {
    final (status, _, _) = await request(
      'PUT',
      '/settings/config',
      from: own(),
      contentType: 'text/plain',
      body: changed(),
    );
    expect(status, 415);
  });

  test('test print reaches the printer', () async {
    final (status, _, _) = await request(
      'POST',
      '/settings/test/front',
      from: own(),
    );
    expect(status, 200);
    while (jobs.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(jobs.single.take(2), [0x1B, 0x40]);
    expect(jobs.single.length, greaterThan(500));
  });

  test('without a save callback there are no settings', () async {
    final plain = await BridgeServer.start(
      const BridgeConfig(port: 0, token: token, origins: {}, printers: {}),
    );
    final r = await http.get('127.0.0.1', plain.port, '/settings');
    expect((await r.close()).statusCode, isNot(200));
    await plain.close();
  });

  test('the default config is valid', () {
    final config = BridgeConfig.fromJson(defaultConfig());
    expect(config.port, 9180);
    expect(config.printers.keys, ['front']);
    expect(config.adminKey, hasLength(greaterThan(23)));
    expect(config.adminKey, isNot(config.token));
    expect(config.toJson()['printers'], {'front': '192.168.1.50:9100'});
  });
}
