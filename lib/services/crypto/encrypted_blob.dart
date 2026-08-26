import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Self-describing binary packing for an AES-GCM [SecretBox], used for every
/// `.bin` file on disk and for the encrypted `backup.json` upload. A fixed
/// magic + version + explicit length fields means decryption never has to
/// guess where nonce/tag/ciphertext boundaries fall, even if the nonce or
/// tag size changes in a future format version.
///
/// Layout:
/// ```
/// offset  size   field
/// 0       4      magic "FFB1" (ASCII)
/// 4       1      format version (uint8)
/// 5       1      nonce length N (uint8)
/// 6       N      nonce bytes
/// 6+N     2      mac length M (uint16, little-endian)
/// 8+N     M      mac (authentication tag) bytes
/// 8+N+M   ...    ciphertext (remaining bytes)
/// ```
class EncryptedBlob {
  static const List<int> _magic = [0x46, 0x46, 0x42, 0x31]; // "FFB1"
  static const int _formatVersion = 1;

  final Uint8List cipherText;
  final Uint8List nonce;
  final Uint8List mac;

  const EncryptedBlob({
    required this.cipherText,
    required this.nonce,
    required this.mac,
  });

  factory EncryptedBlob.fromSecretBox(SecretBox box) {
    return EncryptedBlob(
      cipherText: Uint8List.fromList(box.cipherText),
      nonce: Uint8List.fromList(box.nonce),
      mac: Uint8List.fromList(box.mac.bytes),
    );
  }

  SecretBox toSecretBox() {
    return SecretBox(cipherText, nonce: nonce, mac: Mac(mac));
  }

  Uint8List toBytes() {
    final total = 4 + 1 + 1 + nonce.length + 2 + mac.length + cipherText.length;
    final out = ByteData(total);
    var offset = 0;

    for (final b in _magic) {
      out.setUint8(offset, b);
      offset += 1;
    }
    out.setUint8(offset, _formatVersion);
    offset += 1;
    out.setUint8(offset, nonce.length);
    offset += 1;
    for (final b in nonce) {
      out.setUint8(offset, b);
      offset += 1;
    }
    out.setUint16(offset, mac.length, Endian.little);
    offset += 2;
    for (final b in mac) {
      out.setUint8(offset, b);
      offset += 1;
    }

    final bytes = out.buffer.asUint8List();
    bytes.setRange(offset, offset + cipherText.length, cipherText);
    return bytes;
  }

  static EncryptedBlob fromBytes(Uint8List bytes) {
    if (bytes.length < 8) {
      throw const FormatException('Blob too short to contain a header.');
    }
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) {
        throw const FormatException('Bad magic — not a FrameFlow blob.');
      }
    }
    var offset = 4;
    final version = data.getUint8(offset);
    offset += 1;
    if (version != _formatVersion) {
      throw FormatException('Unsupported blob format version $version.');
    }
    final nonceLen = data.getUint8(offset);
    offset += 1;
    final nonce = bytes.sublist(offset, offset + nonceLen);
    offset += nonceLen;
    final macLen = data.getUint16(offset, Endian.little);
    offset += 2;
    final mac = bytes.sublist(offset, offset + macLen);
    offset += macLen;
    final cipherText = bytes.sublist(offset);

    return EncryptedBlob(
      cipherText: Uint8List.fromList(cipherText),
      nonce: Uint8List.fromList(nonce),
      mac: Uint8List.fromList(mac),
    );
  }
}
