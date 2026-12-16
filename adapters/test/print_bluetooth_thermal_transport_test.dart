import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint_adapters_example/glyphprint_adapters_example.dart';

// The plugin's channel name, from print_bluetooth_thermal 1.2.5
// (lib/print_bluetooth_thermal.dart).
const MethodChannel _channel = MethodChannel('groons.web.app/print');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  late Object? Function(MethodCall call) handler;

  setUp(() {
    calls = [];
    handler = (call) {
      switch (call.method) {
        case 'ispermissionbluetoothgranted':
        case 'bluetoothenabled':
        case 'connect':
        case 'writebytes':
        case 'disconnect':
          return true;
      }
      return null;
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return handler(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  PrintBluetoothThermalTransport make() => PrintBluetoothThermalTransport(
        address: '66:02:BD:06:18:7B',
        settleDelay: Duration.zero,
      );

  test('writeBytes receives a list of ints, not a Uint8List', () async {
    final transport = make();
    await transport.send(Uint8List.fromList([0x1b, 0x40, 0x41]));
    final write = calls.singleWhere((c) => c.method == 'writebytes');
    final args = write.arguments;
    // The Android plugin reads `arguments as? List<Int>`; a Uint8List crosses
    // the channel as a byte array and would be null there.
    expect(args, isNot(isA<Uint8List>()));
    expect(args, isA<List<Object?>>());
    expect(args, [0x1b, 0x40, 0x41]);
  });

  test('send sends everything in a single writeBytes call', () async {
    final transport = make();
    await transport.send(Uint8List(100000));
    expect(calls.where((c) => c.method == 'writebytes'), hasLength(1));
  });

  test('send completes only after the plugin call returns', () async {
    final release = Completer<void>();
    handler = (call) {
      if (call.method == 'writebytes') return release.future.then((_) => true);
      return true;
    };
    final transport = make();
    var done = false;
    final future = transport.send(Uint8List.fromList([1, 2, 3])).then((_) {
      done = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(calls.any((c) => c.method == 'writebytes'), isTrue);
    expect(done, isFalse);
    release.complete();
    await future;
    expect(done, isTrue);
  });

  test('a false result is sendFailed', () async {
    handler = (call) => call.method == 'writebytes' ? false : true;
    final transport = make();
    await expectLater(
      transport.send(Uint8List.fromList([1])),
      throwsA(
        isA<PrinterTransportException>().having(
          (e) => e.failure,
          'failure',
          PrinterTransportFailure.sendFailed,
        ),
      ),
    );
    expect(transport.isConnected, isFalse);
  });

  test('connect false is connectionFailed', () async {
    handler = (call) => call.method == 'connect' ? false : true;
    await expectLater(
      make().connect(),
      throwsA(
        isA<PrinterTransportException>().having(
          (e) => e.failure,
          'failure',
          PrinterTransportFailure.connectionFailed,
        ),
      ),
    );
  });

  test('disconnect always calls the plugin, even after a failed send',
      () async {
    handler = (call) => call.method == 'writebytes' ? false : true;
    final transport = make();
    await expectLater(
      transport.send(Uint8List.fromList([1])),
      throwsA(isA<PrinterTransportException>()),
    );
    calls.clear();
    await transport.disconnect();
    expect(calls.where((c) => c.method == 'disconnect'), hasLength(1));
  });

  test('disconnect is safe when never connected, and twice', () async {
    final transport = make();
    await transport.disconnect();
    await transport.disconnect();
    expect(transport.isConnected, isFalse);
  });
}
