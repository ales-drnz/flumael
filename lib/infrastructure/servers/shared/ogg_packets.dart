import 'dart:math' as math;
import 'dart:typed_data';

/// Async random access: [length] bytes from [offset] (fewer at the end).
typedef OggByteReader = Future<Uint8List> Function(int offset, int length);

/// Upper bound on one header packet we are willing to reassemble. A cover
/// is base64 inside the comment packet, so this admits a ~12 MB image.
const int oggMaxHeaderPacket = 16 * 1024 * 1024;

/// How much [readOggHeaderPackets] reads at a time by default: page headers
/// are 27 bytes and lacing tables a few hundred, and over SMB every read is
/// a round trip.
const int oggDefaultReadAhead = 128 * 1024;

/// The first [count] packets of the first logical stream of an Ogg file —
/// the headers: for Vorbis and Opus, packet 0 is the identification header
/// and packet 1 the comment header (tags and `METADATA_BLOCK_PICTURE`).
///
/// A packet is reassembled from the pages' lacing tables: with a cover in
/// it, the comment packet spans many pages, and the 27-byte page headers
/// between them are not part of it. Reading the comments out of the raw
/// bytes would lose every tag after the first page.
///
/// Reads [readAhead] bytes at a time (0: exactly what is asked, for a
/// reader that reads ahead itself). Null when the file is not an Ogg stream
/// from offset 0, is cut short, or a packet exceeds [maxPacketBytes].
Future<List<Uint8List>?> readOggHeaderPackets(
  OggByteReader read,
  int fileSize, {
  int count = 2,
  int maxPacketBytes = oggMaxHeaderPacket,
  int readAhead = oggDefaultReadAhead,
}) async {
  final reader = readAhead > 0 ? _Window(read, fileSize, readAhead).read : read;
  final packets = <Uint8List>[];
  var packet = BytesBuilder(copy: false);
  var offset = 0;
  int? serial;
  while (offset + 27 <= fileSize) {
    final header = await reader(offset, 27);
    if (header.length < 27 ||
        header[0] != 0x4F || // O
        header[1] != 0x67 || // g
        header[2] != 0x67 || // g
        header[3] != 0x53) {
      // S
      return null;
    }
    final pageSerial = ByteData.sublistView(
      header,
    ).getUint32(14, Endian.little);
    serial ??= pageSerial;
    final segmentCount = header[26];
    final table = Uint8List.fromList(await reader(offset + 27, segmentCount));
    if (table.length < segmentCount) return null;
    final dataOffset = offset + 27 + segmentCount;
    final pageBodySize = table.fold<int>(0, (sum, s) => sum + s);
    offset = dataOffset + pageBodySize;
    // Pages of another logical stream (a multiplexed file) are skipped.
    if (pageSerial != serial) continue;
    final body = await reader(dataOffset, pageBodySize);
    if (body.length < pageBodySize) return null;
    var bodyPos = 0;
    for (final segment in table) {
      packet.add(Uint8List.sublistView(body, bodyPos, bodyPos + segment));
      if (packet.length > maxPacketBytes) return null;
      bodyPos += segment;
      // A lacing value below 255 ends the packet.
      if (segment < 255) {
        packets.add(packet.takeBytes());
        if (packets.length == count) return packets;
        packet = BytesBuilder(copy: false);
      }
    }
  }
  return null;
}

/// Serves reads from one buffered window, refilled [size] bytes at a time.
class _Window {
  _Window(this._read, this._fileSize, this._size);
  final OggByteReader _read;
  final int _fileSize;
  final int _size;
  Uint8List _buf = Uint8List(0);
  int _start = 0;

  Future<Uint8List> read(int offset, int length) async {
    if (offset >= _start && offset + length <= _start + _buf.length) {
      return Uint8List.sublistView(
        _buf,
        offset - _start,
        offset - _start + length,
      );
    }
    final n = math.min(math.max(length, _size), _fileSize - offset);
    if (n <= 0) return Uint8List(0);
    _buf = await _read(offset, n);
    _start = offset;
    return Uint8List.sublistView(_buf, 0, math.min(length, _buf.length));
  }
}
