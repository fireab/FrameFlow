import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../core/errors/app_exceptions.dart';
import 'encrypted_blob.dart';
import 'secure_key_store.dart';

/// AES-256-GCM encrypt/decrypt of in-memory byte buffers (SRS FR-1.4,
/// FR-4.3, NFR 4.1/4.2). Relies on `cryptography_flutter`'s platform-native
/// backend (enabled once via `FlutterCryptography.enable()` at bootstrap)
/// to hit the <100ms/2-5MB budget — the pure-Dart fallback is not fast
/// enough to reliably guarantee that on lower-end devices.
class CryptoService {
  final SecureKeyStore _keyStore;
  final AesGcm _algorithm = AesGcm.with256bits();

  CryptoService(this._keyStore);

  /// FR-1.4: generate a secure random AES-256 key. Callers are responsible
  /// for both persisting it (`SecureKeyStore.saveAesKey`) and surfacing it
  /// once to the user as a base64 Recovery Code — this method only
  /// generates, it never touches storage.
  Future<Uint8List> generateKey() async {
    final secretKey = await _algorithm.newSecretKey();
    return Uint8List.fromList(await secretKey.extractBytes());
  }

  Future<EncryptedBlob> encrypt(Uint8List plaintext) async {
    final keyBytes = await _keyStore.readAesKey();
    if (keyBytes == null) throw const MissingKeyException();
    return _encryptWithKeyBytes(plaintext, keyBytes);
  }

  Future<Uint8List> decrypt(EncryptedBlob blob) async {
    final keyBytes = await _keyStore.readAesKey();
    if (keyBytes == null) throw const MissingKeyException();
    return _decryptWithKeyBytes(blob, keyBytes);
  }

  /// Restore-flow bootstrap (§0.A of the plan): decrypt a downloaded backup
  /// using a key the user just typed in as their Recovery Code, before that
  /// key has been written anywhere. A GCM tag-verification failure here
  /// *is* the "wrong code" signal — no separate validation is needed.
  Future<Uint8List> decryptWithExplicitKey(
    Uint8List packedBytes,
    Uint8List keyBytes,
  ) async {
    final blob = EncryptedBlob.fromBytes(packedBytes);
    return _decryptWithKeyBytes(blob, keyBytes);
  }

  Future<EncryptedBlob> _encryptWithKeyBytes(
    Uint8List plaintext,
    Uint8List keyBytes,
  ) async {
    try {
      final secretKey = SecretKey(keyBytes);
      final box = await _algorithm.encrypt(plaintext, secretKey: secretKey);
      return EncryptedBlob.fromSecretBox(box);
    } catch (e) {
      throw CryptoException('Encryption failed: $e');
    }
  }

  Future<Uint8List> _decryptWithKeyBytes(
    EncryptedBlob blob,
    Uint8List keyBytes,
  ) async {
    try {
      final secretKey = SecretKey(keyBytes);
      final plain = await _algorithm.decrypt(
        blob.toSecretBox(),
        secretKey: secretKey,
      );
      return Uint8List.fromList(plain);
    } on SecretBoxAuthenticationError {
      throw const WrongRecoveryCodeException();
    } catch (e) {
      throw CryptoException('Decryption failed: $e');
    }
  }
}
