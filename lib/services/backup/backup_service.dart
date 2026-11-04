import 'dart:convert';
import 'dart:typed_data';

import '../../core/errors/app_exceptions.dart';
import '../crypto/crypto_service.dart';
import '../crypto/secure_key_store.dart';
import '../storage/repositories/flow_repository.dart';
import '../storage/repositories/photo_repository.dart';
import '../storage/repositories/settings_repository.dart';
import '../storage/repositories/weight_entry_repository.dart';
import '../storage/repositories/workout_log_repository.dart';
import '../telegram/telegram_api.dart';
import 'backup_models.dart';

/// SRS FR-7.*: after every successful sync batch, serialize the local
/// state, encrypt it with the same AES key protecting the photos, and pin
/// it to the top of the chat — replacing (never leaving a gap before
/// removing) whatever was pinned before. On a fresh install, the reverse:
/// find the pin, decrypt it with a Recovery Code the user re-enters, and
/// rebuild everything from it.
class BackupService {
  final TelegramApi _telegramApi;
  final SecureKeyStore _keyStore;
  final CryptoService _crypto;
  final SettingsRepository _settingsRepository;
  final PhotoRepository _photoRepository;
  final WorkoutLogRepository _workoutLogRepository;
  final WeightEntryRepository _weightEntryRepository;
  final FlowRepository _flowRepository;

  /// Serializes overlapping calls instead of letting them race. Multiple
  /// triggers (a photo sync batch, a milestone unlock, a deferred
  /// workout/weight flush) can all decide to back up around the same
  /// moment; without this, two concurrent runs could both read the same
  /// `lastBackupMessageId`, then each try to unpin/delete what the other
  /// just pinned. Chaining onto the previous call's future — with its
  /// error swallowed so one failed attempt can't cancel the next one
  /// queued behind it — means every call still gets its own fresh backup,
  /// just never running at the same time as another.
  Future<void> _inFlight = Future.value();

  Future<void> runBackupIfDue() {
    final next = _inFlight.catchError((_) {}).then((_) => _runBackup());
    _inFlight = next;
    return next;
  }

  BackupService({
    required TelegramApi telegramApi,
    required SecureKeyStore keyStore,
    required CryptoService crypto,
    required SettingsRepository settingsRepository,
    required PhotoRepository photoRepository,
    required WorkoutLogRepository workoutLogRepository,
    required WeightEntryRepository weightEntryRepository,
    required FlowRepository flowRepository,
  }) : _telegramApi = telegramApi,
       _keyStore = keyStore,
       _crypto = crypto,
       _settingsRepository = settingsRepository,
       _photoRepository = photoRepository,
       _workoutLogRepository = workoutLogRepository,
       _weightEntryRepository = weightEntryRepository,
       _flowRepository = flowRepository;

  /// Called once per sync batch that had at least one successful upload
  /// (not per-photo, to avoid re-pinning on every item in a multi-photo
  /// batch). No-ops silently if BYOT onboarding hasn't completed yet.
  Future<void> _runBackup() async {
    final botToken = await _keyStore.readBotToken();
    final chatId = await _keyStore.readChatId();
    if (botToken == null || chatId == null) return;

    final settings = _settingsRepository.getOrCreate();
    final payload = BackupPayload(
      settings: SettingsBackupItem.fromEntity(settings),
      flows: _flowRepository.getAll().map(FlowBackupItem.fromEntity).toList(),
      photos: _photoRepository
          .getAllForBackup()
          .map(PhotoBackupItem.fromEntity)
          .toList(),
      workoutLogs: _workoutLogRepository
          .getAllForBackup()
          .map(WorkoutLogBackupItem.fromEntity)
          .toList(),
      weightEntries: _weightEntryRepository
          .getAllForBackup()
          .map(WeightEntryBackupItem.fromEntity)
          .toList(),
    );

    final jsonBytes = Uint8List.fromList(
      utf8.encode(jsonEncode(payload.toJson())),
    );
    final blob = await _crypto.encrypt(jsonBytes);
    final ref = await _telegramApi.sendDocument(
      botToken: botToken,
      chatId: chatId,
      bytes: blob.toBytes(),
      filename: 'backup.json.bin',
      caption: 'FrameFlow backup — do not delete.',
    );

    // Pin the new backup before touching the old one, so there is never a
    // moment with zero valid backups pinned if this fails partway through.
    await _telegramApi.pinChatMessage(
      botToken: botToken,
      chatId: chatId,
      messageId: ref.messageId,
    );

    final previousMessageId = settings.lastBackupMessageId;
    if (previousMessageId != null && previousMessageId != ref.messageId) {
      try {
        await _telegramApi.unpinChatMessage(
          botToken: botToken,
          chatId: chatId,
          messageId: previousMessageId,
        );
        await _telegramApi.deleteMessage(
          botToken: botToken,
          chatId: chatId,
          messageId: previousMessageId,
        );
      } catch (_) {
        // Best-effort cleanup — the old backup being already gone/unpinned
        // by some other action isn't fatal, the new pin above already
        // succeeded.
      }
    }

    settings.lastBackupMessageId = ref.messageId;
    settings.lastBackupAt = DateTime.now();
    await _settingsRepository.save(settings);
  }

  /// Fresh-install path: [botToken]/[chatId] come from a just-completed
  /// BYOT re-onboarding handshake; [recoveryCode] is what the user re-types
  /// from wherever they saved it. Throws [NoBackupFoundException] if
  /// there's genuinely nothing to restore (treat as a new user), or lets
  /// [WrongRecoveryCodeException] from [CryptoService] propagate if the
  /// code doesn't match.
  Future<void> restoreFromPinnedBackup({
    required String botToken,
    required int chatId,
    required String recoveryCode,
  }) async {
    final chat = await _telegramApi.getChat(botToken: botToken, chatId: chatId);
    final pinned = chat.pinnedMessage;
    final document = pinned?.document;
    if (pinned == null || document == null) {
      throw const NoBackupFoundException(
        'No pinned backup found for this chat.',
      );
    }

    final downloadUrl = await _telegramApi.getFileDownloadUrl(
      botToken: botToken,
      fileId: document.fileId,
    );
    final downloaded = await _telegramApi.downloadFile(downloadUrl);

    final keyBytes = base64Decode(recoveryCode.trim());
    final jsonBytes = await _crypto.decryptWithExplicitKey(
      downloaded,
      keyBytes,
    );
    final payload = BackupPayload.fromJson(
      jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>,
    );

    // Only persist the secrets once decryption has actually succeeded —
    // never write a recovery code we haven't verified works.
    await _keyStore.saveBotToken(botToken);
    await _keyStore.saveChatId(chatId);
    await _keyStore.saveAesKey(keyBytes);

    final restoredSettings = payload.settings.toEntity()
      ..lastBackupMessageId = pinned.messageId
      ..lastBackupAt = DateTime.now();
    await _settingsRepository.replaceForRestore(restoredSettings);
    // Restored Flows get fresh ids on this device; re-link photos and
    // check-ins through the old → new mapping. A version-1 backup has no
    // Flows — everything stays untagged and `LegacyPlanMigration` turns
    // the restored plan into a first Flow afterwards.
    final flowIdMap = await _flowRepository.restoreAll({
      for (final flow in payload.flows) flow.id: flow.toEntity(),
    });
    await _photoRepository.restoreAll(
      payload.photos.map((p) => p.toEntity(flowIdMap)).toList(),
    );
    await _workoutLogRepository.restoreAll(
      payload.workoutLogs.map((w) => w.toEntity(flowIdMap)).toList(),
    );
    await _weightEntryRepository.restoreAll(
      payload.weightEntries.map((w) => w.toEntity()).toList(),
    );
  }
}
