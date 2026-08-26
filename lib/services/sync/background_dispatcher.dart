import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../crypto/secure_key_store.dart';
import '../storage/objectbox_store.dart';
import '../storage/repositories/photo_repository.dart';
import '../telegram/telegram_api.dart';
import '../telegram/telegram_client.dart';
import 'sync_queue.dart';

/// Top-level `workmanager` entry point. Runs in a fresh background Dart
/// isolate, separate from the UI isolate — none of the main isolate's
/// singletons (the open ObjectBox `Store`, the `Dio` client, secure
/// storage) are usable here, so every dependency is constructed from
/// scratch for the duration of the task and torn down before returning.
/// Handles both the periodic sync task and every per-photo one-off task
/// registered by `SyncQueue.enqueue` — both resolve to the same work
/// (`processPendingUploads`), so there's nothing to branch on by task name.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();

    ObjectBoxStore? store;
    try {
      store = await ObjectBoxStore.open();
      final syncQueue = SyncQueue(
        telegramApi: TelegramApi(TelegramClient()),
        keyStore: SecureKeyStore(),
        photoRepository: PhotoRepository(store.store),
      );
      await syncQueue.processPendingUploads();
      return true;
    } catch (_) {
      // Returning false tells WorkManager to retry per its own policy —
      // never crash the isolate, this task will simply get another
      // chance (and the app's own foreground triggers act as a backstop
      // regardless).
      return false;
    } finally {
      store?.close();
    }
  });
}
