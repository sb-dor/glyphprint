# Transport adapters

These snippets are illustrative. `flutter_blue_plus`, `print_bluetooth_thermal`
and similar packages are **not** dependencies of glyphprint and the code here
is not compiled or tested by this repository. Where a package-specific call
is needed, a comment says so; check the package's own documentation for the
real API.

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

## 2. BLE (for example `flutter_blue_plus`) with `sendInChunks`

BLE characteristics accept only a few dozen to a few hundred bytes per write
(the MTU), and a raster receipt is tens of kilobytes, so split it.

```dart
class BleTransport implements PrinterTransport {
  BleTransport(this.deviceName /*, your package's device object */);
  final String deviceName;
  bool _connected = false;

  @override
  String get displayName => deviceName;
  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    // connect to the device and discover the writable characteristic
    // via your package's API
    _connected = true;
  }

  @override
  Future<void> send(Uint8List data) => sendInChunks(
        data,
        chunkSize: 180, // at most MTU - 3; lower it (20) if prints are garbled
        pause: Duration(milliseconds: 10),
        write: (chunk) async {
          // write `chunk` to the characteristic via your package's API and
          // await it (use write-with-response if the printer supports it);
          // this await is the part that must wait for the real write
        },
      );

  @override
  Future<void> disconnect() async {
    // disconnect via your package's API
    _connected = false;
  }
}
```

## 3. Classic Bluetooth (SPP), for example `print_bluetooth_thermal`

Classic packages usually take a list of bytes and complete when the data is
handed to the radio stack. Keep the same shape; chunking is optional but
helps on printers with a small buffer.

```dart
class ClassicBluetoothTransport implements PrinterTransport {
  ClassicBluetoothTransport(this.macAddress);
  final String macAddress;
  bool _connected = false;

  @override
  String get displayName => macAddress;
  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    // open the SPP connection to macAddress via your package's API
    _connected = true;
  }

  @override
  Future<void> send(Uint8List data) => sendInChunks(
        data,
        chunkSize: 1024,
        pause: Duration(milliseconds: 20),
        write: (chunk) async {
          // send `chunk` via your package's API and await the result;
          // if it returns a success flag, throw
          // PrinterTransportException(PrinterTransportFailure.sendFailed)
          // when it is false
        },
      );

  @override
  Future<void> disconnect() async {
    // close the connection via your package's API
    _connected = false;
  }
}
```
