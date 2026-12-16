import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:glyphprint/glyphprint.dart';

/// Which step of the transport failed, used when the plugin error alone does
/// not say what the user should do.
enum BleStage {
  /// Opening the link or discovering services.
  connect,

  /// Writing data.
  send,
}

/// What the adapter state means for printing, or `null` if it is fine (or
/// still settling) and a connection attempt should go ahead.
PrinterTransportFailure? failureForAdapterState(BluetoothAdapterState state) {
  switch (state) {
    case BluetoothAdapterState.unauthorized:
      return PrinterTransportFailure.permissionDenied;
    case BluetoothAdapterState.off:
    case BluetoothAdapterState.turningOff:
      return PrinterTransportFailure.adapterOff;
    case BluetoothAdapterState.unavailable:
      return PrinterTransportFailure.unsupportedPlatform;
    case BluetoothAdapterState.on:
    case BluetoothAdapterState.turningOn:
    case BluetoothAdapterState.unknown:
      return null;
  }
}

/// Maps what `flutter_blue_plus` threw to a [PrinterTransportFailure].
///
/// Known [FbpErrorCode]s are mapped by meaning. Anything else, including
/// platform errors with their own numeric codes, falls back to
/// [PrinterTransportFailure.connectionFailed] while connecting and
/// [PrinterTransportFailure.sendFailed] while sending.
PrinterTransportFailure failureForBleError(Object error, BleStage stage) {
  final fallback = stage == BleStage.connect
      ? PrinterTransportFailure.connectionFailed
      : PrinterTransportFailure.sendFailed;
  if (error is! FlutterBluePlusException ||
      error.platform != ErrorPlatform.fbp) {
    return fallback;
  }
  final code = error.code;
  if (code == null || code < 0 || code >= FbpErrorCode.values.length) {
    return fallback;
  }
  // A lookup, not an exhaustive switch, so a new FbpErrorCode in a later
  // plugin version cannot break the build; it just uses the fallback.
  return _failureByCode[FbpErrorCode.values[code]] ?? fallback;
}

/// Codes with one meaning at every stage. The rest (timeouts, a dropped
/// device, platform-only errors) depend on the stage.
const Map<FbpErrorCode, PrinterTransportFailure> _failureByCode = {
  FbpErrorCode.adapterIsOff: PrinterTransportFailure.adapterOff,
  // Only turnOn() throws this: the user declined to enable Bluetooth.
  FbpErrorCode.userRejected: PrinterTransportFailure.adapterOff,
  FbpErrorCode.serviceNotFound: PrinterTransportFailure.notAPrinter,
  FbpErrorCode.characteristicNotFound: PrinterTransportFailure.notAPrinter,
  FbpErrorCode.connectionCanceled: PrinterTransportFailure.connectionFailed,
};
