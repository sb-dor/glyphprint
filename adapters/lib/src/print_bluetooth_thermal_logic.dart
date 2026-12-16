import 'package:glyphprint/glyphprint.dart';

/// Decides from the two readiness flags the plugin exposes whether a
/// connection attempt can go ahead, and if not, why.
///
/// `print_bluetooth_thermal` reports every failure as a plain `false`, so
/// these two checks, made before connecting, are the only way to tell
/// "Bluetooth is off" or "permission missing" from "printer unreachable".
PrinterTransportFailure? classicPreconditionFailure({
  required bool bluetoothEnabled,
  required bool permissionGranted,
}) {
  if (!permissionGranted) return PrinterTransportFailure.permissionDenied;
  if (!bluetoothEnabled) return PrinterTransportFailure.adapterOff;
  return null;
}

/// Whether [address] is usable as the plugin's device argument: not empty or
/// blank. No MAC syntax is enforced because the plugin takes a Bluetooth MAC
/// on Android and Windows but a peripheral UUID on iOS and macOS.
bool isUsablePrinterAddress(String address) => address.trim().isNotEmpty;
