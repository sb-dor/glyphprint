# Transport adapters

glyphprint has no Bluetooth code. This page shows the contract every adapter
must keep, a plain `Socket` example, and where to find adapters for two popular
Flutter plugins. Those are in the separate, analyzed package
[`adapters/`](https://github.com/sb-dor/glyphprint/blob/main/adapters/), which is **not** a dependency of glyphprint and is
not published with it.

The contract (see `PrinterTransport`): `send` must not complete until the
bytes have actually left the device, because `GlyphPrinter.print` calls
`disconnect` right after it. Return early and the end of the receipt is lost.

## 1. A plain `Socket` (dart:io)

`TcpTransport` already does this; write your own only if you need something
different (TLS, a proxy).

```dart
import 'dart:io';
import 'dart:typed_data';
import 'package:glyphprint/glyphprint.dart';

class SocketTransport implements PrinterTransport {
  SocketTransport(this.host, [this.port = 9100]);
  final String host;
  final int port;
  Socket? _socket;

  @override
  String get displayName => '$host:$port';
  @override
  bool get isConnected => _socket != null;

  @override
  Future<void> connect() async =>
      _socket = await Socket.connect(host, port, timeout: Duration(seconds: 5));

  @override
  Future<void> send(Uint8List data) async {
    _socket!.add(data);
    await _socket!.flush(); // the part that must wait for the real write
  }

  @override
  Future<void> disconnect() async {
    await _socket?.close();
    _socket = null;
  }
}
```

## 2. BLE with `flutter_blue_plus`

`FlutterBluePlusTransport` in
[`adapters/lib/src/flutter_blue_plus_transport.dart`](https://github.com/sb-dor/glyphprint/blob/main/adapters/lib/src/flutter_blue_plus_transport.dart)
connects to a known remote id, finds a writable characteristic (your UUIDs, then
two commonly seen printer UUID pairs, then any writable one), sizes chunks from
the negotiated MTU (`mtu - 3`, clamped to 20..512), and prefers acknowledged
writes so `send` really waits. The selection, chunk sizing and error mapping are
plain functions in
[`ble_selection.dart`](https://github.com/sb-dor/glyphprint/blob/main/adapters/lib/src/ble_selection.dart) and
[`ble_errors.dart`](https://github.com/sb-dor/glyphprint/blob/main/adapters/lib/src/ble_errors.dart), covered by tests.

**iOS note:** the remote id is a per-installation UUID and CoreBluetooth only
reconnects to peripherals the app has already discovered, so scan first.

**Licence:** `flutter_blue_plus` 2.3.17 is free for personal, nonprofit and
educational use and needs a paid commercial licence for any for-profit use,
including by individuals and during development or testing by a for-profit
organisation. It may send limited licence telemetry at build time (package
name, app name and version, plugin version, date). `connect` requires a
`License`, and so does the adapter: pass `License.nonprofit` or
`License.commercial` (`License.free` is deprecated). Read its LICENSE before
using it.

## 3. Bluetooth Classic with `print_bluetooth_thermal`

`PrintBluetoothThermalTransport` in
[`adapters/lib/src/print_bluetooth_thermal_transport.dart`](https://github.com/sb-dor/glyphprint/blob/main/adapters/lib/src/print_bluetooth_thermal_transport.dart)
connects by MAC address (the printer must be paired in system settings), sends
the receipt in a single `writeBytes` call and waits a short settle delay.

Things to know about plugin 1.2.5:

- On Android every `writeBytes` call starts with a line feed (0x0A). It arrives
  before `ESC @`, so for one `GlyphPrinter.print` it only adds a blank line of
  about 3-4 mm at the top of the receipt. Each further `send` would get its own
  line feed at that boundary, which would break a command such as `GS v 0` if
  the data were split across calls, so the adapter never chunks. iOS does not
  add the line feed.
- On Android `writeBytes` runs synchronously on the platform main thread. A
  large receipt on a slow SPP link can freeze the UI or cause an ANR, and
  chunking cannot help because of the line feed.
- The bytes must be passed as a `List<int>` (not a `Uint8List`), or the Android
  side receives null and always answers `false`; the adapter does this.
- The plugin reports every failure as `false`, so only permission and adapter
  state can be told apart from "could not connect". On Android 12+
  `isPermissionBluetoothGranted` itself requests the Bluetooth permissions, so
  a system dialog can appear during `connect()`.

## What is not covered

- **Classic Bluetooth on iOS.** Apple allows it only for accessories in the MFi
  program. The iOS side of `print_bluetooth_thermal` is BLE-only, so a Classic
  SPP printer will not work there.
- **Background printing.** Nothing here keeps a connection alive when the app
  is in the background or killed; print while the app is in the foreground.
- **Permissions, enabling Bluetooth, scanning and choosing a printer.** The
  adapters report `permissionDenied` or `adapterOff`; asking the user is the
  app's job.
- **Real hardware.** The adapters compile against the real plugin APIs and the
  pure logic is unit tested, but no printer was available, so the radio paths
  are untested. Printers differ; expect to tune `drainDelay`,
  `settleDelay` and the UUIDs.
- **Web, Linux and Windows** were not examined beyond what the plugins say.

### Permissions the plugins document

Taken from the plugins' own documentation (versions `flutter_blue_plus` 2.3.17
and `print_bluetooth_thermal` 1.2.5); check the current docs for your versions.

`flutter_blue_plus`, Android (`AndroidManifest.xml`):

```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
```

The plugin also documents a variant that keeps location for scanning, and
`ACCESS_COARSE_LOCATION` up to API 28.

`flutter_blue_plus`, iOS (`Info.plist`): `NSBluetoothAlwaysUsageDescription`.
macOS has its own entries in its README.

`print_bluetooth_thermal`, Android: its manifest declares `INTERNET`,
`BLUETOOTH`, `BLUETOOTH_ADMIN`, `BLUETOOTH_CONNECT` and `BLUETOOTH_SCAN`, which
merge into your app; `BLUETOOTH_CONNECT` and `BLUETOOTH_SCAN` are both required at runtime from
Android 12, and `PrintBluetoothThermal.isPermissionBluetoothGranted` requests
them (a system dialog can appear during `connect()`).
iOS and macOS (`Info.plist`): `NSBluetoothAlwaysUsageDescription` and
`NSBluetoothPeripheralUsageDescription`; macOS also needs the
`com.apple.security.device.bluetooth` entitlement.
