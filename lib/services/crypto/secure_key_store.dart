import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The only place FR-1.5's three secrets (bot token, chat id, AES key) may
/// live. Nothing in [SettingsEntity] or any backup payload ever carries
/// these — they stay exclusively in the platform Keychain/Keystore.
class SecureKeyStore {
  static const _tokenKey = 'ff.telegram.bot_token';
  static const _chatIdKey = 'ff.telegram.chat_id';
  static const _aesKeyKey = 'ff.crypto.aes_key_b64';

  final FlutterSecureStorage _storage;

  SecureKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> saveBotToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  Future<String?> readBotToken() => _storage.read(key: _tokenKey);

  Future<void> saveChatId(int chatId) =>
      _storage.write(key: _chatIdKey, value: chatId.toString());

  Future<int?> readChatId() async {
    final raw = await _storage.read(key: _chatIdKey);
    return raw == null ? null : int.tryParse(raw);
  }

  Future<void> saveAesKey(Uint8List keyBytes) =>
      _storage.write(key: _aesKeyKey, value: base64Encode(keyBytes));

  Future<Uint8List?> readAesKey() async {
    final raw = await _storage.read(key: _aesKeyKey);
    return raw == null ? null : base64Decode(raw);
  }

  /// The "Recovery Code" shown once during onboarding is simply the base64
  /// form of the same AES key stored here — no separate secret to manage.
  Future<String?> readAesKeyAsRecoveryCode() async {
    final raw = await _storage.read(key: _aesKeyKey);
    return raw;
  }

  Future<bool> hasCompletedByotHandshake() async {
    final token = await readBotToken();
    final chatId = await readChatId();
    final key = await readAesKey();
    return token != null && chatId != null && key != null;
  }

  /// Wipes all three secrets — used by "Disconnect Telegram".
  Future<void> clearAll() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _chatIdKey);
    await _storage.delete(key: _aesKeyKey);
  }
}
