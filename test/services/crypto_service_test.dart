import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/core/errors/app_exceptions.dart';
import 'package:frameflow/services/crypto/crypto_service.dart';
import 'package:frameflow/services/crypto/encrypted_blob.dart';
import 'package:frameflow/services/crypto/secure_key_store.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';

/// In-memory fake for [FlutterSecureStoragePlatform] so tests never touch a
/// real Keychain/Keystore.
class _FakeSecureStorage extends FlutterSecureStoragePlatform {
  final Map<String, String> _data = {};

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async => _data[key];

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => _data[key] = value;

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => _data.remove(key);

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async => _data.containsKey(key);

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async => Map.of(_data);

  @override
  Future<void> deleteAll({required Map<String, String> options}) async =>
      _data.clear();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStoragePlatform.instance = _FakeSecureStorage();
  });

  group('EncryptedBlob pack/unpack', () {
    test('round-trips through bytes without loss', () async {
      final keyStore = SecureKeyStore();
      final crypto = CryptoService(keyStore);
      await keyStore.saveAesKey(await crypto.generateKey());

      final plaintext = Uint8List.fromList(List.generate(5000, (i) => i % 256));
      final blob = await crypto.encrypt(plaintext);
      final packed = blob.toBytes();
      final unpacked = EncryptedBlob.fromBytes(packed);

      expect(unpacked.nonce, blob.nonce);
      expect(unpacked.mac, blob.mac);
      expect(unpacked.cipherText, blob.cipherText);
    });

    test('rejects a corrupted magic header', () {
      final bad = Uint8List.fromList([0, 0, 0, 0, 1, 12, 0, 0]);
      expect(() => EncryptedBlob.fromBytes(bad), throwsFormatException);
    });
  });

  group('CryptoService', () {
    test('encrypt then decrypt recovers the original plaintext', () async {
      final keyStore = SecureKeyStore();
      final crypto = CryptoService(keyStore);
      await keyStore.saveAesKey(await crypto.generateKey());

      final plaintext = Uint8List.fromList(
        'a private progress photo'.codeUnits,
      );
      final blob = await crypto.encrypt(plaintext);
      final decrypted = await crypto.decrypt(blob);

      expect(decrypted, plaintext);
    });

    test('decrypt throws MissingKeyException when no key is stored', () async {
      final keyStore = SecureKeyStore();
      final crypto = CryptoService(keyStore);
      final blob = EncryptedBlob(
        cipherText: Uint8List(0),
        nonce: Uint8List(12),
        mac: Uint8List(16),
      );

      expect(() => crypto.decrypt(blob), throwsA(isA<MissingKeyException>()));
    });

    test('decryptWithExplicitKey rejects a wrong recovery key', () async {
      final keyStore = SecureKeyStore();
      final crypto = CryptoService(keyStore);
      final realKey = await crypto.generateKey();
      await keyStore.saveAesKey(realKey);

      final plaintext = Uint8List.fromList('backup.json contents'.codeUnits);
      final blob = await crypto.encrypt(plaintext);
      final packed = blob.toBytes();

      final wrongKey = await crypto.generateKey();

      expect(
        () => crypto.decryptWithExplicitKey(packed, wrongKey),
        throwsA(isA<WrongRecoveryCodeException>()),
      );
    });

    test(
      'decryptWithExplicitKey succeeds with the correct recovery key',
      () async {
        final keyStore = SecureKeyStore();
        final crypto = CryptoService(keyStore);
        final realKey = await crypto.generateKey();
        await keyStore.saveAesKey(realKey);

        final plaintext = Uint8List.fromList('backup.json contents'.codeUnits);
        final blob = await crypto.encrypt(plaintext);
        final packed = blob.toBytes();

        final recovered = await crypto.decryptWithExplicitKey(packed, realKey);
        expect(recovered, plaintext);
      },
    );
  });
}
