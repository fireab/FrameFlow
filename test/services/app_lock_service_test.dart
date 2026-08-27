import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/services/crypto/secure_key_store.dart';
import 'package:frameflow/services/lock/app_lock_service.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';

/// In-memory fake for [FlutterSecureStoragePlatform] so tests never touch a
/// real Keychain/Keystore — mirrors the fake in crypto_service_test.dart.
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

  group('AppLockService', () {
    test('hasPinSet is false until a PIN is set', () async {
      final service = AppLockService(SecureKeyStore());
      expect(await service.hasPinSet(), isFalse);

      await service.setPin('1234');
      expect(await service.hasPinSet(), isTrue);
    });

    test(
      'verifyPin succeeds for the correct PIN and fails for a wrong one',
      () async {
        final service = AppLockService(SecureKeyStore());
        await service.setPin('4321');

        expect(await service.verifyPin('4321'), isTrue);
        expect(await service.verifyPin('0000'), isFalse);
      },
    );

    test('verifyPin returns false when no PIN has ever been set, rather than throwing', () async {
      final service = AppLockService(SecureKeyStore());
      expect(await service.verifyPin('1234'), isFalse);
    });

    test(
      'clearPin removes it — hasPinSet and verifyPin both reflect the reset',
      () async {
        final service = AppLockService(SecureKeyStore());
        await service.setPin('1234');
        await service.clearPin();

        expect(await service.hasPinSet(), isFalse);
        expect(await service.verifyPin('1234'), isFalse);
      },
    );

    test('setPin overwrites a previous PIN entirely — only the newest one verifies', () async {
      final service = AppLockService(SecureKeyStore());
      await service.setPin('1111');
      await service.setPin('2222');

      expect(await service.verifyPin('1111'), isFalse);
      expect(await service.verifyPin('2222'), isTrue);
    });

    test('verifyRecoveryCodeForReset matches the AES key already in secure storage, '
        'not a separately stored secret', () async {
      final keyStore = SecureKeyStore();
      final service = AppLockService(keyStore);
      final keyBytes = Uint8List.fromList(List.generate(32, (i) => i));
      await keyStore.saveAesKey(keyBytes);
      final recoveryCode = await keyStore.readAesKeyAsRecoveryCode();

      expect(await service.verifyRecoveryCodeForReset(recoveryCode!), isTrue);
      expect(
        await service.verifyRecoveryCodeForReset('not-the-real-code'),
        isFalse,
      );
    });

    test('verifyRecoveryCodeForReset tolerates surrounding whitespace from a pasted code', () async {
      final keyStore = SecureKeyStore();
      final service = AppLockService(keyStore);
      final keyBytes = Uint8List.fromList(List.generate(32, (i) => i));
      await keyStore.saveAesKey(keyBytes);
      final recoveryCode = await keyStore.readAesKeyAsRecoveryCode();

      expect(
        await service.verifyRecoveryCodeForReset('  $recoveryCode  \n'),
        isTrue,
      );
    });

    test(
      'verifyRecoveryCodeForReset returns false when no AES key exists at all',
      () async {
        final service = AppLockService(SecureKeyStore());
        expect(await service.verifyRecoveryCodeForReset('anything'), isFalse);
      },
    );
  });
}
