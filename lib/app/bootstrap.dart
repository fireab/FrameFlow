import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../core/constants.dart';
import '../services/sync/background_dispatcher.dart';
import 'app_session.dart';

/// Everything that must happen before `runApp` — plugin registration, the
/// background task scheduler, and the full service graph for the current
/// data space (see `AppSession`).
/// `cryptography_flutter`'s hardware-accelerated backend registers itself
/// automatically (no explicit enable call needed in current versions), so
/// `CryptoService` picks it up as soon as the plugin is a dependency.
/// `Workmanager().initialize` must run before anything tries to register
/// a task.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    AppConstants.syncPeriodicTaskName,
    AppConstants.syncPeriodicTaskName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );

  await AppSession.instance.start();
}
