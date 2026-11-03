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

  /// Serializes every [processPendingUploads] call within this isolate.
  /// Capture, connectivity-restored and app-resume can all trigger a batch
  /// at the same moment; running them concurrently would upload the same
  /// photo twice and let a stale failure write clobber a successful one.
  /// Chained rather than skipped (same shape as `BackupService`) so a
  /// photo captured mid-batch still gets picked up by the run queued
  /// behind it — each run re-queries the pending set fresh.
  Future<void> _inFlight = Future.value();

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
      // Gives the immediate foreground attempt below time to finish first,
      // so the background isolate usually finds nothing left to upload
      // instead of racing it on the same photo.
      initialDelay: AppConstants.syncOneOffInitialDelay,
    );
    unawaited(processPendingUploads());
  }

  Future<SyncBatchResult> processPendingUploads() {
    final next = _inFlight
        .catchError((_) {})
        .then((_) => _processPendingUploads());
    _inFlight = next;
    return next;
  }

  Future<SyncBatchResult> _processPendingUploads() async {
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

    for (final queued in pending) {
      // The in-isolate guard above can't see the `workmanager` background
      // isolate, which has its own `SyncQueue` — re-read the row so a photo
      // that isolate already uploaded is skipped rather than re-sent.
      final photo = _photoRepository.getById(queued.id);
      if (photo == null || photo.isUploaded) continue;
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
        // Re-read before writing: if another isolate uploaded this photo
        // while our attempt was in flight (typically we then failed because
        // it already deleted the `.bin`), writing our stale copy back would
        // erase its remote file id and strand the photo as "pending" with
        // no local file — unviewable forever.
        final latest = _photoRepository.getById(photo.id);
        if (latest == null || latest.isUploaded) continue;
        latest.uploadAttempts += 1;
        latest.nextAttemptAt = DateTime.now().add(
          _backoff.nextDelay(latest.uploadAttempts),
        );
        latest.lastError = e.toString();
        await _photoRepository.update(latest);
        failed++;
      }
    }

    if (succeeded > 0) {
      await onBatchHadSuccess?.call();
    }
    return SyncBatchResult(succeeded: succeeded, failed: failed);
  }
}
