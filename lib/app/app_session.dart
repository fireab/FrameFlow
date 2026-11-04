import 'package:flutter/foundation.dart';

import '../services/notifications/notification_service.dart';
import '../services/storage/objectbox_store.dart';
import '../services/storage/repositories/flow_repository.dart';
import '../services/storage/repositories/settings_repository.dart';
import '../services/sync/connectivity_monitor.dart';
import '../services/sync/sync_queue.dart';
import '../state/app_state.dart';
import 'app_lifecycle_sync_trigger.dart';
import 'service_locator.dart';

/// Owns the service graph for the currently open data space (see
/// `DataSpaces`) and can swap it for another one — a "soft restart".
///
/// The active recovery key changes at three moments: starting fresh with
/// a new key, entering an existing recovery code, and disconnecting. Every
/// service and repository holds the open database, so rather than patch
/// each one, [reopenServices] closes it all and rebuilds it against the
/// key now in secure storage, and [rebuildUi] recreates the Riverpod scope
/// so no screen keeps watching the old database.
class AppSession {
  AppSession._();
  static final AppSession instance = AppSession._();

  /// Bumped by [rebuildUi]; the root widget keys its `ProviderScope` on it.
  final ValueNotifier<int> generation = ValueNotifier(0);

  AppLifecycleSyncTrigger? _syncTrigger;
  AppState? _carryOver;

  Future<void> start() async {
    await setupServiceLocator();
    _startSyncTrigger();
  }

  Future<void> reopenServices({bool mayAdoptLegacy = false}) async {
    _syncTrigger?.stop();
    getIt<ObjectBoxStore>().close();
    await getIt.reset();
    await setupServiceLocator(mayAdoptLegacy: mayAdoptLegacy);
    _startSyncTrigger();
  }

  /// Recreates every provider. [carryOver] becomes the new `AppNotifier`'s
  /// first state instead of a fresh bootstrap — e.g. to stay on the
  /// onboarding step the user was on.
  void rebuildUi({AppState? carryOver}) {
    _carryOver = carryOver;
    generation.value++;
  }

  AppState? takeCarryOver() {
    final state = _carryOver;
    _carryOver = null;
    return state;
  }

  void _startSyncTrigger() {
    _syncTrigger = AppLifecycleSyncTrigger(
      getIt<SyncQueue>(),
      getIt<ConnectivityMonitor>(),
      getIt<NotificationService>(),
      getIt<SettingsRepository>(),
      getIt<FlowRepository>(),
    )..start();
  }
}
