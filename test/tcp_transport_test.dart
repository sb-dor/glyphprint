@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  late ServerSocket server;
  late List<int> received;
  late Completer<void> done;

  setUp(() async {
    received = [];
    done = Completer<void>();
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((s) {
      s.listen(
        received.addAll,
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
      );
    });
  });

  tearDown(() => server.close());

  test('defaults and displayName', () {
    final t = TcpTransport(host: 'printer.local');
    expect(t.displayName, 'TCP printer.local:9100');
    expect(t.sendTimeout, const Duration(seconds: 30));
  });

  test('a flush that never completes times out with sendFailed', () async {
    // Accepts connections but never reads from them, so a payload larger
    // than the OS socket buffers can never be flushed.
    final stuck = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final accepted = <Socket>[];
    stuck.listen(accepted.add);
    addTearDown(() async {
      for (final s in accepted) {
        s.destroy();
      }
      await stuck.close();
    });

    final t = TcpTransport(
      host: '127.0.0.1',
      port: stuck.port,
      sendTimeout: const Duration(milliseconds: 300),
    );
    final big = t.send(Uint8List(16 * 1024 * 1024));
    final small = t.send(Uint8List.fromList([1, 2, 3]));
    await expectLater(
      big,
      throwsA(
        isA<PrinterTransportException>()
            .having(
              (e) => e.failure,
              'failure',
              PrinterTransportFailure.sendFailed,
            )
            .having((e) => e.cause, 'cause', isA<TimeoutException>()),
      ),
    );
    expect(t.isConnected, isFalse);
    // The queued send is not stuck behind the timed-out one.
    await small.timeout(const Duration(seconds: 5));
    await t.disconnect();
  });

  test('connect + send + disconnect delivers exact bytes', () async {
    final t = TcpTransport(host: '127.0.0.1', port: server.port);
    expect(t.isConnected, isFalse);
    await t.connect();
    expect(t.isConnected, isTrue);
    await t.send(Uint8List.fromList([1, 2, 3]));
    await t.disconnect();
    expect(t.isConnected, isFalse);
    await done.future.timeout(const Duration(seconds: 5));
    expect(received, [1, 2, 3]);
  });

  test('send connects first when not connected', () async {
    final t = TcpTransport(host: '127.0.0.1', port: server.port);
    await t.send(Uint8List.fromList([9]));
    expect(t.isConnected, isTrue);
    await t.disconnect();
    await done.future.timeout(const Duration(seconds: 5));
    expect(received, [9]);
  });

  test('connect is idempotent', () async {
    var accepted = 0;
    final s2 = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    s2.listen((_) => accepted++);
    final t = TcpTransport(host: '127.0.0.1', port: s2.port);
    await t.connect();
    await t.connect();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(accepted, 1);
    await t.disconnect();
    await s2.close();
  });

  test('concurrent connect calls open exactly one socket', () async {
    var accepted = 0;
    final s2 = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final first = Completer<void>();
    final sockets = <Socket>[];
    s2.listen((s) {
      sockets.add(s);
      accepted++;
      if (!first.isCompleted) first.complete();
    });
    final t = TcpTransport(host: '127.0.0.1', port: s2.port);
    await Future.wait([t.connect(), t.connect()]);
    await first.future;
    // Both connects have completed; any second connection would already be
    // in the accept queue behind this round trip.
    await t.send(Uint8List.fromList([1]));
    await t.disconnect();
    expect(accepted, 1);
    for (final s in sockets) {
      s.destroy();
    }
    await s2.close();
  });

  test('concurrent sends share one connection and both arrive', () async {
    var accepted = 0;
    final s2 = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final got = <int>[];
    final closed = Completer<void>();
    s2.listen((s) {
      accepted++;
      s.listen(
        got.addAll,
        onDone: () {
          if (!closed.isCompleted) closed.complete();
        },
      );
    });
    final t = TcpTransport(host: '127.0.0.1', port: s2.port);
    await Future.wait([
      t.send(Uint8List.fromList([1, 2])),
      t.send(Uint8List.fromList([3, 4])),
    ]);
    await t.disconnect();
    await closed.future.timeout(const Duration(seconds: 5));
    expect(accepted, 1);
    expect(got, [1, 2, 3, 4]);
    await s2.close();
  });

  test('invalid host throws invalidAddress', () async {
    for (final h in ['bad host!', '']) {
      final t = TcpTransport(host: h);
      await expectLater(
        t.connect(),
        throwsA(
          isA<PrinterTransportException>().having(
            (e) => e.failure,
            'failure',
            PrinterTransportFailure.invalidAddress,
          ),
        ),
      );
    }
  });

  test('closed port throws connectionFailed with cause', () async {
    final tmp = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = tmp.port;
    await tmp.close();
    final t = TcpTransport(host: '127.0.0.1', port: port);
    await expectLater(
      t.connect(),
      throwsA(
        isA<PrinterTransportException>()
            .having(
              (e) => e.failure,
              'failure',
              PrinterTransportFailure.connectionFailed,
            )
            .having((e) => e.cause, 'cause', isNotNull),
      ),
    );
    expect(t.isConnected, isFalse);
  });

  test('send with invalid host throws a PrinterTransportException', () async {
    final t = TcpTransport(host: 'bad host!');
    await expectLater(
      t.send(Uint8List(1)),
      throwsA(isA<PrinterTransportException>()),
    );
  });

  test('disconnect twice does not throw', () async {
    final t = TcpTransport(host: '127.0.0.1', port: server.port);
    await t.connect();
    await t.disconnect();
    await t.disconnect();
    expect(t.isConnected, isFalse);
  });
}
