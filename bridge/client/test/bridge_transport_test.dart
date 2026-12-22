import 'dart:async';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint_bridge_client/glyphprint_bridge_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

BridgeTransport transport(
  Future<http.Response> Function(http.Request) handler, {
  Duration sendTimeout = const Duration(seconds: 5),
}) => BridgeTransport(
  printer: 'front desk',
  token: 'secret-token',
  client: MockClient(handler),
  sendTimeout: sendTimeout,
);

http.Response healthy() =>
    http.Response('{"ok":true,"printers":["front desk"]}', 200);

Matcher fails(PrinterTransportFailure failure) => throwsA(
  isA<PrinterTransportException>().having((e) => e.failure, 'failure', failure),
);

void main() {
  test('connect asks /health with the token', () async {
    late http.Request seen;
    final t = transport((r) async {
      seen = r;
      return healthy();
    });
    await t.connect();
    expect(t.isConnected, isTrue);
    expect(seen.url.toString(), 'http://127.0.0.1:9180/health');
    expect(seen.headers['authorization'], 'Bearer secret-token');
  });

  test('send posts the bytes to the named printer', () async {
    final requests = <http.Request>[];
    final t = transport((r) async {
      requests.add(r);
      return r.method == 'GET' ? healthy() : http.Response('{"ok":true}', 200);
    });
    await t.send(Uint8List.fromList([0x1B, 0x40, 0xFF]));
    expect(requests.last.url.path, '/print/front%20desk');
    expect(requests.last.bodyBytes, [0x1B, 0x40, 0xFF]);
  });

  test('unknown printer is notFound', () {
    final t = transport(
      (r) async => http.Response('{"ok":true,"printers":["other"]}', 200),
    );
    expect(t.connect(), fails(PrinterTransportFailure.notFound));
  });

  test('bad token or origin is permissionDenied', () {
    for (final status in [401, 403]) {
      final t = transport((r) async => http.Response('{}', status));
      expect(t.connect(), fails(PrinterTransportFailure.permissionDenied));
    }
  });

  test('bridge not running is connectionFailed', () {
    final t = transport((r) async => throw http.ClientException('refused'));
    expect(t.connect(), fails(PrinterTransportFailure.connectionFailed));
  });

  test('something else on the port is connectionFailed', () {
    final t = transport((r) async => http.Response('<html>', 200));
    expect(t.connect(), fails(PrinterTransportFailure.connectionFailed));
  });

  test('another server without /health is connectionFailed', () {
    final t = transport((r) async => http.Response('nope', 404));
    expect(t.connect(), fails(PrinterTransportFailure.connectionFailed));
  });

  test('the failure reported by the bridge is passed on', () async {
    final t = transport(
      (r) async => r.method == 'GET'
          ? healthy()
          : http.Response('{"error":"connectionFailed"}', 502),
    );
    await expectLater(
      t.send(Uint8List(1)),
      fails(PrinterTransportFailure.connectionFailed),
    );
    expect(t.isConnected, isFalse);
  });

  test('a send that gets no answer is sendFailed', () {
    final t = transport(
      (r) => r.method == 'GET'
          ? Future.value(healthy())
          : Completer<http.Response>().future,
      sendTimeout: const Duration(milliseconds: 50),
    );
    expect(t.send(Uint8List(1)), fails(PrinterTransportFailure.sendFailed));
  });
}
