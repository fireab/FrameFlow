import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:workmanager/workmanager.dart';

import '../../core/constants.dart';
import '../crypto/secure_key_store.dart';
import '../storage/repositories/photo_repository.dart';
import '../telegram/telegram_api.dart';
import 'backoff_policy.dart';

class SyncBatchResult {
  final int succeeded;
  final int failed;
  const SyncBatchResult({required this.succeeded, required this.failed});
}

/// FR-5.*: the upload queue. [processPendingUploads] is the actual worker,
/// called from three independent triggers (a `workmanager` periodic task,
/// a foregrounded connectivity listener, and app-resume) because Android
/// WorkManager and iOS BGTaskScheduler have very different reliability
/// profiles — see `AppLifecycleSyncTrigger` and `background_dispatcher.dart`.
///
/// Retries forever under [ExponentialBackoff] rather than giving up — a
/// captured photo's local `.bin` + DB row are the user's only pre-upload
/// copy.
class SyncQueue {
  final TelegramApi _telegramApi;
  final SecureKeyStore _keyStore;
  final PhotoRepository _photoRepository;
  final ExponentialBackoff _backoff;

  /// Called once per batch that had at least one successful upload — wired
  /// to `BackupService.runBackupIfDue()` at composition time (phase 5),
  /// kept as a callback so this class has no direct dependency on backup.
  final Future<void> Function()? onBatchHadSuccess;

  SyncQueue({
    required TelegramApi telegramApi,
    required SecureKeyStore keyStore,
    required PhotoRepository photoRepository,
    ExponentialBackoff? backoff,
    this.onBatchHadSuccess,
  }) : _telegramApi = telegramApi,
       _keyStore = keyStore,
       _photoRepository = photoRepository,
       _backoff = backoff ?? ExponentialBackoff();

  /// Called right after `CaptureFlowService` writes a new photo row.
  /// Schedules a constrained one-off `workmanager` task as a durability
  /// net (in case the app is killed before the opportunistic attempt
  /// below finishes) and, since the caller is by definition in the
  /// foreground (capture only happens while the app is open), also
  /// attempts an immediate sync without waiting for that task to fire.
  Future<void> enqueue(int photoId) async {
    await Workmanager().registerOneOffTask(
      '${AppConstants.syncOneOffTaskNamePrefix}$photoId',
      AppConstants.syncPeriodicTaskName,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
    unawaited(processPendingUploads());
  }

  Future<SyncBatchResult> processPendingUploads() async {
    final pending = _photoRepository.getPendingUploads();
    if (pending.isEmpty) return const SyncBatchResult(succeeded: 0, failed: 0);

    final botToken = await _keyStore.readBotToken();
    final chatId = await _keyStore.readChatId();
    if (botToken == null || chatId == null) {
      // Not onboarded (or mid-disconnect) — nothing to upload to yet.
      return const SyncBatchResult(succeeded: 0, failed: 0);
    }

    var succeeded = 0;
    var failed = 0;

    for (final photo in pending) {
      final localPath = photo.localPath;
      if (localPath == null) {
        // Already uploaded and cleaned up but not marked so — shouldn't
        // happen, but skip rather than crash the whole batch on it.
        continue;
      }
      try {
        final bytes = await File(localPath).readAsBytes();
        final ref = await _telegramApi.sendDocument(
          botToken: botToken,
          chatId: chatId,
          bytes: bytes,
          filename: p.basename(localPath),
        );
        photo.remoteFileId = ref.fileId;
        photo.remoteFileUniqueId = ref.fileUniqueId;
        photo.remoteMessageId = ref.messageId;
        photo.isUploaded = true;
        photo.lastError = null;
        photo.nextAttemptAt = null;

        final file = File(localPath);
        if (await file.exists()) await file.delete(); // FR-5.5
        photo.localPath = null;

        await _photoRepository.update(photo);
        succeeded++;
      } catch (e) {
        photo.uploadAttempts += 1;
        photo.nextAttemptAt = DateTime.now().add(
          _backoff.nextDelay(photo.uploadAttempts),
        );
        photo.lastError = e.toString();
        await _photoRepository.update(photo);
        failed++;
      }
    }

    if (succeeded > 0) {
      await onBatchHadSuccess?.call();
    }
    return SyncBatchResult(succeeded: succeeded, failed: failed);
  }
}
