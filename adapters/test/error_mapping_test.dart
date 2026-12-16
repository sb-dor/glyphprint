import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint_adapters_example/glyphprint_adapters_example.dart';

FlutterBluePlusException fbp(FbpErrorCode code) =>
    FlutterBluePlusException(ErrorPlatform.fbp, 'fn', code.index, 'x');

void main() {
  group('failureForAdapterState', () {
    test('maps each state', () {
      expect(
        failureForAdapterState(BluetoothAdapterState.unauthorized),
        PrinterTransportFailure.permissionDenied,
      );
      expect(
        failureForAdapterState(BluetoothAdapterState.off),
        PrinterTransportFailure.adapterOff,
      );
      expect(
        failureForAdapterState(BluetoothAdapterState.turningOff),
        PrinterTransportFailure.adapterOff,
      );
      expect(
        failureForAdapterState(BluetoothAdapterState.unavailable),
        PrinterTransportFailure.unsupportedPlatform,
      );
      expect(failureForAdapterState(BluetoothAdapterState.on), isNull);
      expect(failureForAdapterState(BluetoothAdapterState.turningOn), isNull);
      expect(failureForAdapterState(BluetoothAdapterState.unknown), isNull);
    });
  });

  group('failureForBleError', () {
    test('adapter off and a declined turn-on are adapterOff', () {
      expect(
        failureForBleError(fbp(FbpErrorCode.adapterIsOff), BleStage.connect),
        PrinterTransportFailure.adapterOff,
      );
      expect(
        failureForBleError(fbp(FbpErrorCode.userRejected), BleStage.connect),
        PrinterTransportFailure.adapterOff,
      );
    });

    test('missing service or characteristic means not a printer', () {
      for (final code in [
        FbpErrorCode.serviceNotFound,
        FbpErrorCode.characteristicNotFound,
      ]) {
        expect(
          failureForBleError(fbp(code), BleStage.send),
          PrinterTransportFailure.notAPrinter,
        );
      }
    });

    test('generic errors depend on the stage', () {
      for (final code in [
        FbpErrorCode.timeout,
        FbpErrorCode.deviceIsDisconnected,
      ]) {
        expect(
          failureForBleError(fbp(code), BleStage.connect),
          PrinterTransportFailure.connectionFailed,
        );
        expect(
          failureForBleError(fbp(code), BleStage.send),
          PrinterTransportFailure.sendFailed,
        );
      }
    });

    test('platform codes and foreign errors use the stage fallback', () {
      final native = FlutterBluePlusException(
        ErrorPlatform.android,
        'fn',
        6,
        'x',
      );
      expect(
        failureForBleError(native, BleStage.send),
        PrinterTransportFailure.sendFailed,
      );
      expect(
        failureForBleError(StateError('x'), BleStage.connect),
        PrinterTransportFailure.connectionFailed,
      );
      expect(
        failureForBleError(
          FlutterBluePlusException(ErrorPlatform.fbp, 'fn', null, null),
          BleStage.send,
        ),
        PrinterTransportFailure.sendFailed,
      );
      expect(
        failureForBleError(
          FlutterBluePlusException(ErrorPlatform.fbp, 'fn', 999, null),
          BleStage.connect,
        ),
        PrinterTransportFailure.connectionFailed,
      );
    });
  });

  group('classic helpers', () {
    test('permission is reported before adapter state', () {
      expect(
        classicPreconditionFailure(
          bluetoothEnabled: false,
          permissionGranted: false,
        ),
        PrinterTransportFailure.permissionDenied,
      );
      expect(
        classicPreconditionFailure(
          bluetoothEnabled: false,
          permissionGranted: true,
        ),
        PrinterTransportFailure.adapterOff,
      );
      expect(
        classicPreconditionFailure(
          bluetoothEnabled: true,
          permissionGranted: true,
        ),
        isNull,
      );
    });

    test('address must not be blank', () {
      expect(isUsablePrinterAddress('66:02:BD:06:18:7B'), isTrue);
      expect(isUsablePrinterAddress(' '), isFalse);
      expect(isUsablePrinterAddress(''), isFalse);
    });
  });
}
