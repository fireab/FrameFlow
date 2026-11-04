import 'dart:async';

import 'package:get_it/get_it.dart';

import '../services/backup/backup_service.dart';
import '../services/camera/capture_service.dart';
import '../services/camera/image_compressor.dart';
import '../services/capture/capture_flow_service.dart';
import '../services/crypto/crypto_service.dart';
import '../services/crypto/secure_key_store.dart';
import '../services/export/gallery_export_service.dart';
import '../services/flows/flow_service.dart';
import '../services/flows/legacy_plan_migration.dart';
import '../services/lock/app_lock_service.dart';
import '../services/lock/unlock_rule_engine.dart';
import '../services/notifications/notification_service.dart';
import '../services/storage/objectbox_store.dart';
import '../services/storage/repositories/flow_repository.dart';
import '../services/storage/repositories/photo_repository.dart';
import '../services/storage/repositories/settings_repository.dart';
import '../services/storage/repositories/weight_entry_repository.dart';
import '../services/storage/repositories/workout_log_repository.dart';
import '../services/sync/connectivity_monitor.dart';
import '../services/sync/sync_queue.dart';
import '../services/telegram/telegram_api.dart';
import '../services/telegram/telegram_client.dart';

final GetIt getIt = GetIt.instance;

/// Wires every service together exactly once at app startup. Framework-
/// agnostic on purpose — nothing here assumes a particular UI state
/// management choice, so the UI layer only ever depends on these
/// registrations through the abstract shapes each service already exposes.
/// [mayAdoptLegacy] — see `ObjectBoxStore.open`.
Future<void> setupServiceLocator({bool mayAdoptLegacy = true}) async {
  final objectBoxStore = await ObjectBoxStore.open(
    mayAdoptLegacy: mayAdoptLegacy,
  );
  getIt.registerSingleton<ObjectBoxStore>(objectBoxStore);

  getIt.registerLazySingleton<SecureKeyStore>(() => SecureKeyStore());
  getIt.registerLazySingleton<CryptoService>(
    () => CryptoService(getIt<SecureKeyStore>()),
  );
  getIt.registerLazySingleton<AppLockService>(
    () => AppLockService(getIt<SecureKeyStore>()),
  );
  getIt.registerLazySingleton<GalleryExportService>(
    () => GalleryExportService(),
  );

  getIt.registerLazySingleton<PhotoRepository>(
    () => PhotoRepository(objectBoxStore.store),
  );
  getIt.registerLazySingleton<SettingsRepository>(
    () => SettingsRepository(objectBoxStore.store),
  );
  getIt.registerLazySingleton<WorkoutLogRepository>(
    () => WorkoutLogRepository(objectBoxStore.store),
  );
  getIt.registerLazySingleton<WeightEntryRepository>(
    () => WeightEntryRepository(objectBoxStore.store),
  );
  getIt.registerLazySingleton<FlowRepository>(
    () => FlowRepository(objectBoxStore.store),
  );
  getIt.registerLazySingleton<FlowService>(
    () => FlowService(
      flowRepository: getIt<FlowRepository>(),
      photoRepository: getIt<PhotoRepository>(),
    ),
  );
  getIt.registerLazySingleton<LegacyPlanMigration>(
    () => LegacyPlanMigration(
      flowRepository: getIt<FlowRepository>(),
      settingsRepository: getIt<SettingsRepository>(),
      photoRepository: getIt<PhotoRepository>(),
      workoutLogRepository: getIt<WorkoutLogRepository>(),
    ),
  );

  getIt.registerLazySingleton<TelegramClient>(() => TelegramClient());
  getIt.registerLazySingleton<TelegramApi>(
    () => TelegramApi(getIt<TelegramClient>()),
  );

  getIt.registerLazySingleton<ConnectivityMonitor>(() => ConnectivityMonitor());

  getIt.registerLazySingleton<UnlockRuleEngine>(() {
    final engine = UnlockRuleEngine(
      getIt<PhotoRepository>(),
      getIt<WorkoutLogRepository>(),
    );
    // Milestone unlocks fire an immediate notification rather than a
    // scheduled one — wired here rather than baked into the engine so it
    // has no direct dependency on the notification plugin. Also triggers
    // an immediate backup: without this, a milestone unlock only gets
    // backed up whenever the next photo sync batch happens to run, so a
    // reinstall+restore in between could pull a pinned backup that still
    // shows the photo as locked (SRS FR-7 — once unlocked, always unlocked).
    engine.onMilestoneUnlocked = (photo) {
      getIt<NotificationService>().showImmediateUnlockAlert(photo);
      unawaited(getIt<BackupService>().runBackupIfDue());
    };
    return engine;
  });

  getIt.registerLazySingleton<BackupService>(
    () => BackupService(
      telegramApi: getIt<TelegramApi>(),
      keyStore: getIt<SecureKeyStore>(),
      crypto: getIt<CryptoService>(),
      settingsRepository: getIt<SettingsRepository>(),
      photoRepository: getIt<PhotoRepository>(),
      workoutLogRepository: getIt<WorkoutLogRepository>(),
      weightEntryRepository: getIt<WeightEntryRepository>(),
      flowRepository: getIt<FlowRepository>(),
    ),
  );

  getIt.registerLazySingleton<SyncQueue>(
    () => SyncQueue(
      telegramApi: getIt<TelegramApi>(),
      keyStore: getIt<SecureKeyStore>(),
      photoRepository: getIt<PhotoRepository>(),
      onBatchHadSuccess: () => getIt<BackupService>().runBackupIfDue(),
    ),
  );

  getIt.registerLazySingleton<NotificationService>(() => NotificationService());
  await getIt<NotificationService>().init();

  getIt.registerLazySingleton<ImageCompressor>(() => ImageCompressor());
  getIt.registerLazySingleton<CaptureService>(() => CaptureService());

  getIt.registerLazySingleton<CaptureFlowService>(
    () => CaptureFlowService(
      compressor: getIt<ImageCompressor>(),
      crypto: getIt<CryptoService>(),
      photoRepository: getIt<PhotoRepository>(),
      settingsRepository: getIt<SettingsRepository>(),
      flowRepository: getIt<FlowRepository>(),
      workoutLogRepository: getIt<WorkoutLogRepository>(),
      unlockRuleEngine: getIt<UnlockRuleEngine>(),
      enqueueForSync: (photoId) => getIt<SyncQueue>().enqueue(photoId),
    ),
  );
}
