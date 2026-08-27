import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/errors/app_exceptions.dart';
import '../crypto/crypto_service.dart';
import '../camera/image_compressor.dart';
import '../lock/unlock_rule_engine.dart';
import '../storage/entities/photo_entity.dart';
import '../storage/repositories/photo_repository.dart';
import '../storage/repositories/settings_repository.dart';
import '../storage/repositories/workout_log_repository.dart';

/// The single seam the UI calls after a raw camera frame comes in —
/// composes FR-4.2 (compress) -> FR-4.3 (encrypt) -> FR-4.4 (write `.bin`)
/// -> FR-4.5 (DB record with computed unlock date) -> FR-5.1 (enqueue for
/// background sync).
class CaptureFlowService {
  final ImageCompressor _compressor;
  final CryptoService _crypto;
  final PhotoRepository _photoRepository;
  final SettingsRepository _settingsRepository;
  final WorkoutLogRepository _workoutLogRepository;
  final UnlockRuleEngine _unlockRuleEngine;

  /// Decoupled from `SyncQueue` directly so this service can be built and
  /// tested before the background sync layer exists — wired to
  /// `SyncQueue.enqueue` at composition time (see `service_locator.dart`).
  final Future<void> Function(int photoId) enqueueForSync;

  CaptureFlowService({
    required ImageCompressor compressor,
    required CryptoService crypto,
    required PhotoRepository photoRepository,
    required SettingsRepository settingsRepository,
    required WorkoutLogRepository workoutLogRepository,
    required UnlockRuleEngine unlockRuleEngine,
    required this.enqueueForSync,
  }) : _compressor = compressor,
       _crypto = crypto,
       _photoRepository = photoRepository,
       _settingsRepository = settingsRepository,
       _workoutLogRepository = workoutLogRepository,
       _unlockRuleEngine = unlockRuleEngine;

  Future<PhotoEntity> captureAndQueue(Uint8List rawBytes) async {
    final settingsBeforeCapture = _settingsRepository.getOrCreate();
    final capturedToday = _photoRepository.countCapturedOn(DateTime.now());
    if (capturedToday >= settingsBeforeCapture.maxPhotosPerDay) {
      throw DailyPhotoLimitReachedException(
        settingsBeforeCapture.maxPhotosPerDay,
      );
    }

    final compressed = await _compressor.compressUnderLimit(rawBytes);
    final blob = await _crypto.encrypt(compressed);
    final packedBytes = blob.toBytes();

    final capturedAt = DateTime.now();
    final localPath = await _writeBinFile(packedBytes, capturedAt);

    final settings = _settingsRepository.getOrCreate();
    final workoutCount = _workoutLogRepository.currentCount();
    final unlockDate = _unlockRuleEngine.computeUnlockDate(
      capturedAt: capturedAt,
      settings: settings,
    );

    final notificationId = settings.nextNotificationId;
    settings.nextNotificationId += 1;
    await _settingsRepository.save(settings);

    final isMilestone =
        settings.lockRuleType == LockRuleType.milestone.snapshotValue;

    final photo = PhotoEntity(
      localPath: localPath,
      capturedAt: capturedAt,
      unlockDate: unlockDate,
      workoutCountAtCapture: workoutCount,
      lockRuleTypeSnapshot: settings.lockRuleType,
      milestoneThresholdSnapshot: isMilestone
          ? settings.lockRuleMilestoneThreshold
          : null,
      notificationId: notificationId,
    );

    final id = await _photoRepository.insert(photo);
    photo.id = id;
    await enqueueForSync(id);
    return photo;
  }

  Future<String> _writeBinFile(Uint8List bytes, DateTime capturedAt) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(docsDir.path, 'frameflow-photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    final filename = 'photo_${capturedAt.microsecondsSinceEpoch}.bin';
    final file = File(p.join(photosDir.path, filename));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
