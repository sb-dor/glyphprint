import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:glyphprint/glyphprint.dart';

import 'ble_errors.dart';
import 'ble_selection.dart';

/// A [PrinterTransport] for Bluetooth **Low Energy** printers, built on
/// `flutter_blue_plus`.
///
/// What it does:
///
/// - Connects to a device you already know by its remote id (the MAC address
///   on Android, a per-installation UUID on iOS). It does **not** scan; use
///   `FlutterBluePlus.startScan` in your app to let the user pick a printer.
/// - Discovers services and picks the characteristic to write to with
///   [selectWriteCharacteristic]: the [serviceUuid]/[characteristicUuid] you
///   pass, otherwise the pairs in [commonPrinterUuidPairs], otherwise the first
///   writable characteristic outside the generic GAP/GATT/Device Information
///   services. The built-in pairs (`49535343-...` and `ffe0`/`ffe1`) are
///   **commonly seen on cheap printers, not universal**. If a printer is not
///   recognised, find its UUIDs with a BLE scanner app and pass them in.
/// - Requests [requestedMtu] on connect (`flutter_blue_plus` honours this on
///   Android only; iOS negotiates the MTU itself) and splits every payload into
///   chunks of `mtu - 3` bytes, clamped to 20..512 (see [bleChunkSizeForMtu]).
/// - Writes with response whenever the characteristic supports it, which makes
///   each write acknowledged and so satisfies the contract that [send] does not
///   complete before the bytes have left the device.
///
/// Limits, honestly:
///
/// - If the characteristic only supports write **without** response, nothing
///   acknowledges the data. The transport paces chunks by
///   [withoutResponsePause] and waits [drainDelay] after the last one, which is
///   a guess about how fast the printer drains its buffer. Raise both if the
///   end of long receipts goes missing. iOS can also refuse an
///   unacknowledged write while its queue is full; that surfaces as
///   [PrinterTransportFailure.sendFailed].
/// - One connection at a time per instance; concurrent [send] calls run one
///   after another.
/// - Permissions and turning Bluetooth on are the app's job. The adapter state
///   is checked on [connect] and reported as
///   [PrinterTransportFailure.adapterOff] or
///   [PrinterTransportFailure.permissionDenied].
/// - **iOS needs a scan first.** The remote id on iOS is a per-installation
///   UUID, and CoreBluetooth only reconnects to peripherals this app has
///   already discovered, so scan (`FlutterBluePlus.startScan`) before calling
///   [connect]. Saved ids can stop resolving after a reinstall.
/// - **Licence.** `flutter_blue_plus` 2.3.17 is not BSD: it is free for
///   personal use, nonprofits and education, and requires a paid commercial
///   licence for any for-profit use, including by individuals and including
///   development and testing by a for-profit organisation (its LICENSE,
///   section 3). The software may also send limited licence telemetry at build
///   time (package name, app name and version, plugin version, date; LICENSE
///   section 1.4). You pass the licence you hold as [license]:
///   `License.nonprofit` or `License.commercial` (`License.free` is
///   deprecated). This package does not choose it for you.
class FlutterBluePlusTransport implements PrinterTransport {
  /// Creates a transport for the BLE device with [remoteId].
  FlutterBluePlusTransport({
    required this.remoteId,
    required this.license,
    this.name,
    this.serviceUuid,
    this.characteristicUuid,
    this.requestedMtu = 512,
    this.maxChunkSize = maxBleChunkSize,
    this.connectTimeout = const Duration(seconds: 20),
    this.withoutResponsePause = const Duration(milliseconds: 20),
    this.drainDelay = const Duration(milliseconds: 500),
  }) {
    if (maxChunkSize < minBleChunkSize || maxChunkSize > maxBleChunkSize) {
      throw ArgumentError.value(
        maxChunkSize,
        'maxChunkSize',
        'must be between $minBleChunkSize and $maxBleChunkSize',
      );
    }
  }

  /// The device's remote id: a MAC address on Android, a UUID on iOS.
  final String remoteId;

  /// The `flutter_blue_plus` license you use it under. See its LICENSE.
  final License license;

  /// A name for [displayName]; the remote id is used if null.
  final String? name;

  /// Service UUID to write to. When set (alone or with [characteristicUuid]),
  /// there is no auto-discovery fallback.
  final String? serviceUuid;

  /// Characteristic UUID to write to. See [serviceUuid].
  final String? characteristicUuid;

  /// MTU to request on connect (Android only), or null to leave it alone.
  final int? requestedMtu;

  /// Upper bound for a chunk, between [minBleChunkSize] and [maxBleChunkSize].
  final int maxChunkSize;

  /// How long to wait for the connection.
  final Duration connectTimeout;

  /// Pause between chunks when writing without response.
  final Duration withoutResponsePause;

  /// Wait after the last unacknowledged chunk, so the printer can drain its
  /// buffer before the link is closed.
  final Duration drainDelay;

  BluetoothDevice? _device;
  BluetoothCharacteristic? _characteristic;
  BleWriteMode _mode = BleWriteMode.withResponse;
  Future<void>? _connecting;
  Future<void> _sendQueue = Future<void>.value();

  @override
  String get displayName => 'BLE ${name ?? remoteId}';

  @override
  bool get isConnected =>
      _characteristic != null && (_device?.isConnected ?? false);

  /// Connects and finds the characteristic to write to. Does nothing if
  /// already connected.
  ///
  /// Throws [PrinterTransportException] with `adapterOff`, `permissionDenied`
  /// or `unsupportedPlatform` from the adapter state, `connectionFailed` if the
  /// link cannot be opened, and `notAPrinter` if no suitable characteristic is
  /// found (the link is closed again in that case).
  @override
  Future<void> connect() {
    if (isConnected) return Future<void>.value();
    return _connecting ??= _open().whenComplete(() => _connecting = null);
  }

  Future<void> _open() async {
    if (remoteId.trim().isEmpty) {
      throw PrinterTransportException(
        PrinterTransportFailure.invalidAddress,
        cause: remoteId,
      );
    }
    final BluetoothAdapterState adapter;
    try {
      adapter = await FlutterBluePlus.adapterState.first;
    } catch (e) {
      throw PrinterTransportException(
        failureForBleError(e, BleStage.connect),
        cause: e,
      );
    }
    final adapterFailure = failureForAdapterState(adapter);
    if (adapterFailure != null) {
      throw PrinterTransportException(adapterFailure, cause: adapter);
    }

    final device = BluetoothDevice.fromId(remoteId);
    try {
      await device.connect(
        license: license,
        timeout: connectTimeout,
        mtu: requestedMtu,
      );
    } catch (e) {
      throw PrinterTransportException(
        failureForBleError(e, BleStage.connect),
        cause: e,
      );
    }

    try {
      final services = await device.discoverServices();
      final byInfoKey = <BleCharacteristicInfo, BluetoothCharacteristic>{};
      for (final service in services) {
        for (final c in service.characteristics) {
          final p = c.properties;
          byInfoKey[BleCharacteristicInfo(
                serviceUuid: service.serviceUuid.str128,
                characteristicUuid: c.characteristicUuid.str128,
                canWrite: p.write,
                canWriteWithoutResponse: p.writeWithoutResponse,
              )] =
              c;
        }
      }
      final chosen = selectWriteCharacteristic(
        byInfoKey.keys.toList(),
        serviceUuid: serviceUuid,
        characteristicUuid: characteristicUuid,
      );
      if (chosen == null) {
        await _quietDisconnect(device);
        throw const PrinterTransportException(
          PrinterTransportFailure.notAPrinter,
        );
      }
      _device = device;
      _characteristic = byInfoKey[chosen];
      _mode = chooseWriteMode(chosen);
    } on PrinterTransportException {
      rethrow;
    } catch (e) {
      await _quietDisconnect(device);
      throw PrinterTransportException(
        failureForBleError(e, BleStage.connect),
        cause: e,
      );
    }
  }

  /// Writes [data] in chunks and completes after the last write.
  ///
  /// Connects first if needed. With write-with-response each chunk is
  /// acknowledged before the next; see the class documentation for the
  /// unacknowledged case. Failures are
  /// [PrinterTransportFailure.sendFailed] (or a more specific failure for
  /// adapter and characteristic errors) with the original error as `cause`.
  @override
  Future<void> send(Uint8List data) {
    final result = _sendQueue.then((_) => _sendNow(data));
    _sendQueue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _sendNow(Uint8List data) async {
    await connect();
    final device = _device;
    final characteristic = _characteristic;
    if (device == null || characteristic == null) {
      throw const PrinterTransportException(PrinterTransportFailure.sendFailed);
    }
    final unacknowledged = _mode == BleWriteMode.withoutResponse;
    try {
      await sendInChunks(
        data,
        chunkSize: bleChunkSizeForMtu(device.mtuNow, maxChunk: maxChunkSize),
        pause: unacknowledged ? withoutResponsePause : Duration.zero,
        write: (chunk) =>
            characteristic.write(chunk, withoutResponse: unacknowledged),
      );
      if (unacknowledged && data.isNotEmpty) {
        await Future<void>.delayed(drainDelay);
      }
    } catch (e) {
      throw PrinterTransportException(
        failureForBleError(e, BleStage.send),
        cause: e,
      );
    }
  }

  /// Closes the connection. Safe to call when not connected, and twice.
  @override
  Future<void> disconnect() async {
    final device = _device;
    _device = null;
    _characteristic = null;
    if (device != null) await _quietDisconnect(device);
  }

  Future<void> _quietDisconnect(BluetoothDevice device) async {
    try {
      await device.disconnect();
    } catch (_) {
      // Already gone, or the platform refused; nothing useful to do.
    }
  }
}
