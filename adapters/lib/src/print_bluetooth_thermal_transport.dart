import 'dart:io' show Platform;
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
/// - **The payload goes in one `writeBytes` call, on purpose.** In plugin
///   1.2.5 the Android code puts a line feed (0x0A) in front of the bytes of
///   every `writeBytes` call. It arrives before `ESC @`, so for a normal
///   `GlyphPrinter.print` (which calls [send] exactly once) it only adds one
///   blank line, roughly 3-4 mm, at the top of every receipt. But every extra
///   [send] gets its own line feed at its boundary, so splitting the data
///   across calls, with `sendInChunks` or by hand, would drop a `0x0A` into
///   the middle of a command such as `GS v 0` and break the raster. iOS does
///   not add the line feed.
/// - **`writeBytes` runs synchronously on Android's platform (main) thread.**
///   A large receipt over a slow SPP link can freeze the UI or trigger an
///   ANR, and chunking cannot help because of the line feed above. Keep
///   receipts small, or use a printer and plugin that write off the main
///   thread.
/// - The bytes are passed to the plugin as a `List<int>`, not a `Uint8List`:
///   the Android side reads `arguments as? List<Int>`, which is null for the
///   byte array a `Uint8List` becomes, and `writeBytes` would always return
///   `false`.
/// - The plugin never throws: every failure, including a missing permission or
///   a printer out of range, is a bare `false`. [connect] checks permission and
///   adapter state first (on Android, iOS and macOS) so those two can be told
///   apart; everything else is [PrinterTransportFailure.connectionFailed] and
///   the real reason is not available.
/// - On Android 12+ `isPermissionBluetoothGranted` **requests**
///   `BLUETOOTH_CONNECT` and `BLUETOOTH_SCAN`, so a system dialog can appear
///   during [connect]. Both are required.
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
      // The plugin answers these only on Android, iOS and macOS (elsewhere it
      // returns false, which would be misread as a refusal).
      if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
        final precondition = classicPreconditionFailure(
          permissionGranted:
              await PrintBluetoothThermal.isPermissionBluetoothGranted,
          bluetoothEnabled: await PrintBluetoothThermal.bluetoothEnabled,
        );
        if (precondition != null) {
          throw PrinterTransportException(precondition);
        }
      }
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
      final ok = await PrintBluetoothThermal.writeBytes(
        List<int>.of(data, growable: false),
      );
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
    // Always call the plugin: a failed send clears [_connected] while the
    // plugin's static connection may still be open (notably on iOS).
    _connected = false;
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {
      // Already closed or the platform refused; the state is reset either way.
    }
  }
}
