/// Plain-Dart helpers for the BLE adapter: UUID normalisation, picking the
/// characteristic to write to, and sizing chunks.
///
/// Nothing in this file imports a Bluetooth plugin, so all of it runs in a
/// unit test without hardware.
library;

/// The 128-bit suffix every 16-bit and 32-bit Bluetooth UUID expands with.
const String _baseUuidSuffix = '-0000-1000-8000-00805f9b34fb';

/// Returns [uuid] as a lower-case 128-bit string with dashes, for comparison.
///
/// Accepts 16-bit (`ffe1`), 32-bit (`0000ffe1`), and 128-bit forms with or
/// without dashes or surrounding braces. Throws [FormatException] for anything
/// else.
String normalizeUuid(String uuid) {
  final hex = uuid.trim().toLowerCase().replaceAll(RegExp(r'[{}\-]'), '');
  if (!RegExp(r'^[0-9a-f]+$').hasMatch(hex)) {
    throw FormatException('Not a hexadecimal UUID', uuid);
  }
  switch (hex.length) {
    case 4:
      return '0000$hex$_baseUuidSuffix';
    case 8:
      return '$hex$_baseUuidSuffix';
    case 32:
      return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
          '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
          '${hex.substring(20)}';
  }
  throw FormatException('UUID must have 4, 8 or 32 hex digits', uuid);
}

/// A service and characteristic pair, by UUID.
class BleUuidPair {
  /// Creates a pair. UUIDs are normalised with [normalizeUuid].
  BleUuidPair(String service, String characteristic)
      : service = normalizeUuid(service),
        characteristic = normalizeUuid(characteristic);

  /// Normalised service UUID.
  final String service;

  /// Normalised characteristic UUID.
  final String characteristic;
}

/// UUID pairs that are **commonly seen** on cheap BLE thermal printers.
///
/// This is a list of habits, not a standard: Bluetooth defines no printer
/// profile for receipts, so a printer may use anything. Unknown models need
/// their UUIDs passed explicitly to the transport (a BLE scanner app shows
/// them).
final List<BleUuidPair> commonPrinterUuidPairs = List.unmodifiable([
  // Microchip/ISSC "transparent UART", used by many 58 mm and 80 mm models.
  BleUuidPair(
    '49535343-fe7d-4ae5-8fa9-9fafd205e455',
    '49535343-8841-43f4-a8d4-ecbe34729bb3',
  ),
  // The generic "FFE0/FFE1" serial module found in a lot of cheap hardware.
  BleUuidPair('ffe0', 'ffe1'),
]);

/// The facts about one discovered characteristic that selection needs.
class BleCharacteristicInfo {
  /// Creates a descriptor. UUIDs are normalised with [normalizeUuid].
  BleCharacteristicInfo({
    required String serviceUuid,
    required String characteristicUuid,
    this.canWrite = false,
    this.canWriteWithoutResponse = false,
  })  : serviceUuid = normalizeUuid(serviceUuid),
        characteristicUuid = normalizeUuid(characteristicUuid);

  /// Normalised service UUID.
  final String serviceUuid;

  /// Normalised characteristic UUID.
  final String characteristicUuid;

  /// Supports write with response (acknowledged).
  final bool canWrite;

  /// Supports write without response (not acknowledged).
  final bool canWriteWithoutResponse;

  /// Whether any kind of write is possible.
  bool get isWritable => canWrite || canWriteWithoutResponse;
}

/// Standard services whose writable characteristics are never a printer's
/// data pipe: Generic Access (1800), Generic Attribute (1801), Device
/// Information (180a).
final Set<String> _genericServices = {
  normalizeUuid('1800'),
  normalizeUuid('1801'),
  normalizeUuid('180a'),
};

/// Picks the characteristic to send print data to, or `null` if none fits.
///
/// - If [serviceUuid] and/or [characteristicUuid] is given, only a writable
///   characteristic matching what was given is accepted. There is no fallback,
///   because a wrong guess would send ESC/POS bytes to unrelated hardware.
/// - Otherwise the pairs in [knownPairs] are tried in order.
/// - If none matches and [allowAnyWritable] is true, the first writable
///   characteristic outside the generic GAP/GATT/Device Information services
///   is used.
BleCharacteristicInfo? selectWriteCharacteristic(
  List<BleCharacteristicInfo> discovered, {
  String? serviceUuid,
  String? characteristicUuid,
  List<BleUuidPair>? knownPairs,
  bool allowAnyWritable = true,
}) {
  final writable = discovered.where((c) => c.isWritable).toList();
  if (serviceUuid != null || characteristicUuid != null) {
    final service = serviceUuid == null ? null : normalizeUuid(serviceUuid);
    final characteristic =
        characteristicUuid == null ? null : normalizeUuid(characteristicUuid);
    for (final c in writable) {
      if ((service == null || c.serviceUuid == service) &&
          (characteristic == null || c.characteristicUuid == characteristic)) {
        return c;
      }
    }
    return null;
  }
  for (final pair in knownPairs ?? commonPrinterUuidPairs) {
    for (final c in writable) {
      if (c.serviceUuid == pair.service &&
          c.characteristicUuid == pair.characteristic) {
        return c;
      }
    }
  }
  if (allowAnyWritable) {
    for (final c in writable) {
      if (!_genericServices.contains(c.serviceUuid)) return c;
    }
  }
  return null;
}

/// How bytes are written to a characteristic.
enum BleWriteMode {
  /// The peripheral acknowledges each write, so the future completes after the
  /// printer's stack has accepted the data. Preferred: it satisfies the
  /// `PrinterTransport.send` contract without guessing.
  withResponse,

  /// No acknowledgement. The future completes when the phone has queued the
  /// write, so the transport must pace the chunks and wait afterwards.
  withoutResponse,
}

/// Prefers acknowledged writes whenever the characteristic supports them.
BleWriteMode chooseWriteMode(BleCharacteristicInfo characteristic) =>
    characteristic.canWrite
        ? BleWriteMode.withResponse
        : BleWriteMode.withoutResponse;

/// The smallest payload every BLE link can carry: the default ATT MTU of 23
/// minus 3 bytes of header.
const int minBleChunkSize = 20;

/// The largest value of an attribute in ATT (512 bytes), so a larger chunk is
/// never valid however big the MTU.
const int maxBleChunkSize = 512;

/// Bytes of payload that fit in one write for a negotiated [mtu]: `mtu - 3`,
/// clamped to [minBleChunkSize]..[maxBleChunkSize] (or [maxChunk] if lower).
///
/// An MTU below 23 (a stale or bogus reading) yields [minBleChunkSize]. Throws
/// [ArgumentError] if [maxChunk] is outside the allowed bounds.
int bleChunkSizeForMtu(int mtu, {int maxChunk = maxBleChunkSize}) {
  if (maxChunk < minBleChunkSize || maxChunk > maxBleChunkSize) {
    throw ArgumentError.value(
      maxChunk,
      'maxChunk',
      'must be between $minBleChunkSize and $maxBleChunkSize',
    );
  }
  final payload = mtu - 3;
  if (payload < minBleChunkSize) return minBleChunkSize;
  return payload > maxChunk ? maxChunk : payload;
}
