import 'dart:typed_data';

/// Writes [data] through [write] in consecutive slices of at most [chunkSize]
/// bytes.
///
/// Each [write] is awaited before the next starts, so writes never overlap.
/// [pause] is awaited between chunks (not after the last), for links that need
/// breathing room such as BLE. Empty [data] results in zero writes. Throws
/// [ArgumentError] if [chunkSize] is less than 1. Errors from [write]
/// propagate unchanged and stop the sending.
///
/// Intended for transports with a small buffer or MTU, since a raster receipt
/// can be tens of kilobytes.
Future<void> sendInChunks(
  Uint8List data, {
  required int chunkSize,
  required Future<void> Function(Uint8List chunk) write,
  Duration pause = Duration.zero,
}) async {
  if (chunkSize < 1) {
    throw ArgumentError.value(chunkSize, 'chunkSize', 'must be at least 1');
  }
  for (var offset = 0; offset < data.length; offset += chunkSize) {
    final end = offset + chunkSize < data.length
        ? offset + chunkSize
        : data.length;
    await write(Uint8List.sublistView(data, offset, end));
    if (end < data.length && pause > Duration.zero) {
      await Future<void>.delayed(pause);
    }
  }
}
