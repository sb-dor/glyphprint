import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'print_bluetooth_thermal_logic.dart';

/// A [PrinterTransport] for Bluetooth printers, built on
/// `print_bluetooth_thermal`.
///
/// On Android this is **Bluetooth Classic (SPP)**: the printer must already be
/// paired in the system settings, and you connect by its MAC address (get it
/// from `PrintBluetoothThermal.pairedBluetooths`). The plugin's own iOS and
/// macOS code talks BLE to a short list of known printer UUIDs, and takes the
/// peripheral UUID instead of a MAC; Windows has its own implementation. Only
/// Android was read in detail for this adapter.
///
/// How it keeps the `send` contract: `writeBytes` returns after the Android
/// plugin has written to the socket stream and called `flush()`, and reports
/// success as `true`. A `false` becomes [PrinterTransportFailure.sendFailed].
/// After the write the adapter waits [settleDelay] because a flushed
/// `BluetoothSocket` can still hold bytes in the stack, and
/// `GlyphPrinter.print` disconnects the moment [send] completes.
///
/// Limits, honestly:
///
/// - The payload goes in **one** `writeBytes` call and is deliberately not
///   split with `sendInChunks`. In the plugin version this was written against
///   (1.2.5) the Android code inserts a `\n` (0x0A) byte at the start of every
///   `writeBytes` call, so chunking would put line feeds into the middle of the
///   raster data. The plugin itself already writes in 16 KB pieces on Android
///   and in small pieces on iOS. The one leading line feed is harmless on most
///   printers; check yours.
/// - The plugin never throws: every failure, including a missing permission or
///   a printer out of range, is a bare `false`. [connect] checks permission and
///   adapter state first so those two can be told apart; everything else is
///   [PrinterTransportFailure.connectionFailed] and the real reason is not
///   available.
/// - [settleDelay] is a guess; raise it if the tail of a receipt is lost.
/// - The plugin keeps one connection for the whole app (it is all static), so
///   two instances of this transport cannot print to two printers at once.
/// - iOS cannot use Bluetooth Classic printers without Apple's MFi program;
///   the iOS path of the plugin is BLE-only.
class PrintBluetoothThermalTransport implements PrinterTransport {
  /// Creates a transport for the printer at [address].
  PrintBluetoothThermalTransport({
    required this.address,
    this.name,
    this.settleDelay = const Duration(milliseconds: 500),
  });

  /// Bluetooth MAC address (Android, Windows) or peripheral UUID (iOS, macOS).
  final String address;

  /// A name for [displayName]; the address is used if null.
  final String? name;

  /// Wait after the write returns, before [send] completes.
  final Duration settleDelay;

  bool _connected = false;
  Future<void>? _connecting;
  Future<void> _sendQueue = Future<void>.value();

  @override
  String get displayName => 'Bluetooth ${name ?? address}';

  @override
  bool get isConnected => _connected;

  /// Checks permission and adapter state, then connects. Does nothing if
  /// already connected.
  ///
  /// Throws [PrinterTransportException] with `invalidAddress`,
  /// `permissionDenied`, `adapterOff`, or `connectionFailed` when the plugin
  /// answers `false` or throws.
  @override
  Future<void> connect() {
    if (_connected) return Future<void>.value();
    return _connecting ??= _open().whenComplete(() => _connecting = null);
  }

  Future<void> _open() async {
    if (!isUsablePrinterAddress(address)) {
      throw PrinterTransportException(
        PrinterTransportFailure.invalidAddress,
        cause: address,
      );
    }
    try {
      final precondition = classicPreconditionFailure(
        permissionGranted:
            await PrintBluetoothThermal.isPermissionBluetoothGranted,
        bluetoothEnabled: await PrintBluetoothThermal.bluetoothEnabled,
      );
      if (precondition != null) throw PrinterTransportException(precondition);
      final ok = await PrintBluetoothThermal.connect(
        macPrinterAddress: address,
      );
      if (!ok) {
        throw const PrinterTransportException(
          PrinterTransportFailure.connectionFailed,
        );
      }
      _connected = true;
    } on PrinterTransportException {
      rethrow;
    } catch (e) {
      throw PrinterTransportException(
        PrinterTransportFailure.connectionFailed,
        cause: e,
      );
    }
  }

  /// Writes [data] in one `writeBytes` call and waits [settleDelay].
  ///
  /// Connects first if needed. A `false` result or an exception from the
  /// plugin marks the transport disconnected and throws
  /// [PrinterTransportFailure.sendFailed].
  @override
  Future<void> send(Uint8List data) {
    final result = _sendQueue.then((_) => _sendNow(data));
    _sendQueue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _sendNow(Uint8List data) async {
    await connect();
    if (data.isEmpty) return;
    try {
      final ok = await PrintBluetoothThermal.writeBytes(data);
      if (!ok) {
        throw const PrinterTransportException(
          PrinterTransportFailure.sendFailed,
        );
      }
      await Future<void>.delayed(settleDelay);
    } on PrinterTransportException {
      _connected = false;
      rethrow;
    } catch (e) {
      _connected = false;
      throw PrinterTransportException(
        PrinterTransportFailure.sendFailed,
        cause: e,
      );
    }
  }

  /// Closes the connection. Safe to call when not connected, and twice.
  @override
  Future<void> disconnect() async {
    if (!_connected) return;
    _connected = false;
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {
      // Already closed or the platform refused; the state is reset either way.
    }
  }
}
