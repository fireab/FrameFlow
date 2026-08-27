# Sync

How an encrypted photo gets from the device to the user's Telegram chat, and
what happens if that fails.

## Four triggers — three automatic, one manual

Android `workmanager` and iOS `BGTaskScheduler` have very different
reliability profiles — iOS is opportunistic and can delay or skip execution
for hours. So `SyncQueue.processPendingUploads()` (the actual worker) is
called from three independent automatic places rather than relying on any
one of them, plus a manual one the user can trigger directly:

1. **A periodic `workmanager` task**, registered in `bootstrap.dart`, every
   15 minutes, requires `NetworkType.connected`.
2. **A live connectivity listener** —
   `lib/app/app_lifecycle_sync_trigger.dart` subscribes to
   `ConnectivityMonitor.onConnectivityChanged()` and calls
   `processPendingUploads()` the moment the device comes back online.
3. **App resume/launch** — the same `AppLifecycleSyncTrigger`, via
   `WidgetsBindingObserver.didChangeAppLifecycleState`, plus once at
   `start()` (app cold launch).
4. **Settings → tap the sync-status row** — `AppNotifier.syncNow()`, see
   below.

The foreground triggers (2 and 3) are the real workhorses; the periodic task
is a backstop for while the app isn't open; the manual trigger exists purely
for user reassurance/control, not because the automatic ones are unreliable.

## Manual sync (`AppNotifier.syncNow()`)

`SyncStatusSection` (`lib/features/settings/sync_status_section.dart`), at
the bottom of Settings, is a tappable row showing what's outstanding —
photos waiting to upload (`PhotoRepository`/`photosProvider`, filtered to
`!isUploaded`), whether a workout/weight/settings write is waiting on its
deferred backup flush (`AppState.backupDirty` — see
[`06-backup-restore.md`](06-backup-restore.md)'s "Deferred flush for
settings/workout/weight"), and how long ago the last backup pinned
successfully (`SettingsEntity.lastBackupAt`).

**Disabled when there's genuinely nothing pending** — `canSync =
!allSynced` gates both the `onTap` (`GestureDetector(onTap: null, ...)`
when there's nothing to do — Flutter's normal way of making a widget
non-interactive) and whether the trailing refresh icon even renders. A tap
that can't do anything useful shouldn't look tappable.

```dart
Future<ManualSyncResult> syncNow() async {
  if (!await _connectivityMonitor.isOnlineNow()) {
    return ManualSyncResult.offline;
  }
  await _syncQueue.processPendingUploads();
  await _backupService.runBackupIfDue();
  if (state.backupDirty) state = state.copyWith(backupDirty: false);
  return ManualSyncResult.synced;
}
```

Connectivity is checked **first**, deliberately — without that check, an
offline tap would let `processPendingUploads()` actually attempt (and fail)
every pending photo's upload, incrementing `uploadAttempts` and scheduling a
real backoff delay for something that was never going to succeed. Checking
first means an offline tap just says so, with nothing marked as a failed
attempt. Unlike the automatic deferred-flush path (which only runs
`runBackupIfDue()` when something is actually marked dirty), a manual tap
always calls it — the point of tapping is "make sure everything's caught
up right now," so it should refresh `lastBackupAt` even if nothing had
technically changed since the last one.

## Enqueueing a new photo

`SyncQueue.enqueue(photoId)` (`lib/services/sync/sync_queue.dart`), called
right after `CaptureFlowService` inserts the `PhotoEntity` row, does two
things:

1. Registers a constrained one-off `workmanager` task as a durability net,
   in case the app process dies before step 2 finishes.
2. Fires `processPendingUploads()` immediately (not awaited) — since capture
   only happens while the app is in the foreground, there's no reason to
   wait for a background trigger.

## The upload batch

`processPendingUploads()`:

1. Reads all photos with `PhotoRepository.getPendingUploads()` (not yet
   uploaded). Returns early if empty or if BYOT secrets aren't in secure
   storage yet (not onboarded, or mid-disconnect).
2. For each pending photo: reads the local `.bin`, calls
   `TelegramApi.sendDocument()`.
   - **On success**: stores `remoteFileId`/`remoteFileUniqueId`/`remoteMessageId`,
     sets `isUploaded = true`, clears `lastError`/`nextAttemptAt`, **deletes
     the local `.bin` file**, and sets `localPath = null` — all in the same
     `PhotoRepository.update()` call, so there's never a moment where
     neither `localPath` nor `remoteFileId` correctly points to where the
     photo actually lives. See [`03-encryption.md`](03-encryption.md) for
     why deleting the local copy here is safe (it was never plaintext, and
     the delete only happens after the upload is durably confirmed).
   - **On failure**: increments `uploadAttempts`, computes
     `nextAttemptAt` via `ExponentialBackoff`, records `lastError`. The photo
     stays in the pending set and will be retried by the next trigger.
3. If **any** photo in the batch succeeded, calls
   `onBatchHadSuccess` — wired to `BackupService.runBackupIfDue()` — once per
   batch, not once per photo, to avoid re-pinning a backup on every item of
   a multi-photo batch.

## Retry policy: never gives up

`lib/services/sync/backoff_policy.dart` — `ExponentialBackoff`:

- Base delay: 30 seconds
- Factor: ×2 per attempt
- Cap: 6 hours
- Jitter: ±20%, so many photos failing at once don't all retry in lockstep

There's no dead-letter policy. A captured photo's local `.bin` + database row
are the user's only pre-upload copy of that photo — silently giving up after
N attempts would mean permanent data loss, so it retries forever at the
capped interval instead.

## The background isolate

`lib/services/sync/background_dispatcher.dart`'s `callbackDispatcher()` is
the `workmanager` entry point (both the periodic task and every per-photo
one-off task resolve to the same work — there's nothing to branch on by task
name). It runs in a **fresh isolate**, separate from the UI isolate, so none
of the main isolate's singletons (the open ObjectBox `Store`, the `Dio`
client, secure storage) are usable. Every dependency
(`ObjectBoxStore.open()`, a fresh `TelegramApi`/`TelegramClient`, a fresh
`SecureKeyStore`, a fresh `PhotoRepository`) is constructed from scratch for
the task's duration and torn down (`store.close()`) before returning.
Returning `false` from the task tells WorkManager to retry per its own
policy — the isolate never crashes outright.

## Known real-world limitation

Confirmed during this project's development on a Samsung device: some OEMs
(observed: Samsung's "Freecess" process-freezing) can prevent a scheduled
background broadcast from actually surfacing its intended effect, even
though AlarmManager/WorkManager itself fires exactly on schedule at the OS
level (`libbinder.IPCThreadState: Sending oneway calls to frozen process` in
logcat is the tell). This is why the foreground triggers exist as the real
mechanism rather than trusting the periodic background task alone — the same
category of issue that motivated the notification catch-up mechanism (see
[`08-notifications.md`](08-notifications.md)).
