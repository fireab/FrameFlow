import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../crypto/secure_key_store.dart';

/// The app-lock PIN gate. Deliberately independent of [CryptoService]'s
/// AES key — this only ever guards whether the UI is allowed to render,
/// never whether data can be decrypted. That separation is the whole
/// point: forgetting the PIN can never become a second way to lose access
/// to actual photo data, and "forgot PIN" recovers instantly in-app by
/// re-proving ownership of the (already-known, already-working) Recovery
/// Code rather than requiring a reinstall.
class AppLockService {
  final SecureKeyStore _keyStore;
  final Sha256 _hasher = Sha256();

  AppLockService(this._keyStore);

  Future<bool> hasPinSet() async => (await _keyStore.readPinHash()) != null;

  Future<void> setPin(String pin) async {
    final salt = _generateSalt();
    final hash = await _hashPin(pin, salt);
    await _keyStore.savePinSalt(salt);
    await _keyStore.savePinHash(hash);
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _keyStore.readPinSalt();
    final storedHash = await _keyStore.readPinHash();
    if (salt == null || storedHash == null) return false;
    final hash = await _hashPin(pin, salt);
    return hash == storedHash;
  }

  Future<void> clearPin() => _keyStore.clearPin();

  /// "Forgot PIN" recovery: the Recovery Code the user already saved
  /// during onboarding is just the base64 form of the AES key already
  /// sitting in secure storage on this device — re-entering it correctly
  /// is proof of ownership without any network round-trip or re-onboarding.
  Future<bool> verifyRecoveryCodeForReset(String recoveryCode) async {
    final storedKeyB64 = await _keyStore.readAesKeyAsRecoveryCode();
    return storedKeyB64 != null && storedKeyB64.trim() == recoveryCode.trim();
  }

  String _generateSalt() {
    final random = Random.secure();
    final bytes = Uint8List.fromList(
      List.generate(16, (_) => random.nextInt(256)),
    );
    return base64Encode(bytes);
  }

  Future<String> _hashPin(String pin, String saltB64) async {
    final saltBytes = base64Decode(saltB64);
    final pinBytes = utf8.encode(pin);
    final combined = Uint8List.fromList([...saltBytes, ...pinBytes]);
    final hash = await _hasher.hash(combined);
    return base64Encode(hash.bytes);
  }
}
