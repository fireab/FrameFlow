import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../core/constants.dart';
import '../services/notifications/notification_service.dart';
import '../services/storage/repositories/flow_repository.dart';
import '../services/storage/repositories/settings_repository.dart';
import '../services/sync/background_dispatcher.dart';
import '../services/sync/connectivity_monitor.dart';
import '../services/sync/sync_queue.dart';
import 'app_lifecycle_sync_trigger.dart';
import 'service_locator.dart';

/// Everything that must happen before `runApp` — plugin registration, the
/// background task scheduler, and the full service graph.
/// `cryptography_flutter`'s hardware-accelerated backend registers itself
/// automatically (no explicit enable call needed in current versions), so
/// `CryptoService` picks it up as soon as the plugin is a dependency.
/// `Workmanager().initialize` must run before anything tries to register
/// a task.
Future<AppLifecycleSyncTrigger> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    AppConstants.syncPeriodicTaskName,
    AppConstants.syncPeriodicTaskName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );

  await setupServiceLocator();

  final syncTrigger = AppLifecycleSyncTrigger(
    getIt<SyncQueue>(),
    getIt<ConnectivityMonitor>(),
    getIt<NotificationService>(),
    getIt<SettingsRepository>(),
    getIt<FlowRepository>(),
  );
  syncTrigger.start();
  return syncTrigger;
}
