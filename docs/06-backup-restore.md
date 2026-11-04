# Backup & restore

There is no FrameFlow server. The backup mechanism is: serialize everything
except secrets, encrypt it with the same AES key used for photos, upload it
to the same Telegram chat, and pin it so it's always easy to find again.

## What gets backed up

`BackupPayload` (`lib/services/backup/backup_models.dart`) — five parts,
each with its own `*BackupItem` DTO with `toJson`/`fromJson`/`fromEntity`/`toEntity`.
**Format version 2** added `FlowBackupItem` (every Flow, with its id on
the backing-up device) and `flowId` on photos and workout check-ins. A
version-1 backup (no `flows`, no `flowId`) still restores — see below.

- **`SettingsBackupItem`**: schedule, lock rule config, `trackingStartedAt`,
  `appLockGracePeriodMinutes`, `weightUnit`. Explicitly **excludes**
  `isOnboarded` (always `true` in a restored row, set directly in
  `toEntity()`) and the device-local notification catch-up timestamps
  (`lastGymCatchUpAt`/`lastPhotoCatchUpAt` — per-device state, not user
  configuration). The App Lock **PIN hash/salt are also excluded** — they
  don't even live in `SettingsEntity` to begin with (see
  [`11-app-lock.md`](11-app-lock.md)); only the grace-period *duration* is a
  backed-up preference, never the PIN itself. A restore on a new device
  always needs its own fresh PIN.
- **`PhotoBackupItem`** list: everything about each photo *except*
  `localPath` (device-specific, meaningless post-reinstall — a restored row
  always has `localPath == null`, meaning any unlocked photo gets fetched
  from Telegram on demand via `remoteFileId` the first time it's viewed; see
  [`03-encryption.md`](03-encryption.md)).
- **`WorkoutLogBackupItem`** list: the full workout log history, since
  the milestone lock rule depends on total count, not a snapshot.
- **`WeightEntryBackupItem`** list: the full weight history — see
  [`12-weight-tracker.md`](12-weight-tracker.md). `BackupPayload.fromJson`
  defaults this to `[]` when the key is absent entirely, so a backup written
  before this feature existed still restores cleanly.

The three BYOT secrets (bot token, chat id, AES key) are **structurally
absent** from this payload — there's no field for them anywhere in
`BackupPayload`. They're re-established through onboarding (token/chat id)
and the Recovery Code prompt (AES key) on restore, never round-tripped
through the backup file itself.

## What it actually looks like

This is the **decrypted** plaintext (`BackupPayload.toJson()`) — the file
actually sitting on Telegram is this same JSON run through AES-256-GCM and
packed into `EncryptedBlob` bytes (see [`03-encryption.md`](03-encryption.md)),
so opening the `.bin` document directly in Telegram shows ciphertext, not
this:

```json
{
  "formatVersion": 1,
  "settings": {
    "profileName": "Alex",
    "gymWeekdaysMask": 42,
    "gymTimeMinutesOfDay": 1020,
    "photoWeekdaysMask": 1,
    "photoTimeMinutesOfDay": 480,
    "maxPhotosPerDay": 1,
    "lockRuleType": "fixedDuration",
    "lockRuleFixedDurationDays": 30,
    "lockRuleFixedDayOfMonthPresetIndex": 0,
    "lockRuleMilestoneThreshold": 12,
    "trackingStartedAt": "2026-06-01T09:00:00.000",
    "appLockGracePeriodMinutes": 2,
    "weightUnit": "kg"
  },
  "photos": [
    {
      "remoteFileId": "BQACAgEAAxkBAAI...",
      "remoteFileUniqueId": "AgAD...",
      "remoteMessageId": 481,
      "capturedAt": "2026-08-01T08:03:00.000",
      "unlockDate": "2026-08-31T08:03:00.000",
      "isUploaded": true,
      "workoutCountAtCapture": 14,
      "lockRuleTypeSnapshot": "fixedDuration",
      "milestoneThresholdSnapshot": null,
      "notificationId": 10007
    }
  ],
  "workoutLogs": [
    { "loggedAt": "2026-08-26T18:20:00.000", "source": "manualCheckIn" }
  ],
  "weightEntries": [
    { "loggedAt": "2026-08-27T07:05:00.000", "value": 78.4, "unit": "kg" }
  ]
}
```

Every field maps 1:1 to a `toJson()` method in `backup_models.dart` — see
"What gets backed up" above for what each one means and why it's (or isn't)
included.

## When a backup runs

`BackupService.runBackupIfDue()` (`lib/services/backup/backup_service.dart`)
is called from four places — three automatic, one manual:

1. **`SyncQueue.onBatchHadSuccess`** — immediately, after any sync batch that
   uploaded at least one photo.
2. **`UnlockRuleEngine.onMilestoneUnlocked`** — immediately, the moment a
   milestone photo transitions from locked to unlocked (added specifically
   to close a staleness gap; see [`07-unlock-rules.md`](07-unlock-rules.md)).
3. **A deferred flush for workout check-ins and weight entries** — see
   below. This one used to also call `runBackupIfDue()` immediately, right
   after every single log/delete; that version shipped, then got replaced
   by the deferred design once it became clear firing a full re-upload on
   every tap was wasteful and, worse, could race with itself (see
   "Concurrency" below).
4. **`AppNotifier.syncNow()`** — the user explicitly tapping the sync-status
   row at the bottom of Settings. See [`05-sync.md`](05-sync.md)'s "Manual
   sync" for the full method — unlike the deferred flush below, this one
   always calls `runBackupIfDue()`, not only when something is marked
   dirty, since the whole point of tapping is "confirm everything's caught
   up right now."

It no-ops silently if BYOT onboarding hasn't completed yet (no token/chat id
in secure storage).

### Deferred flush for settings/workout/weight

Logging or deleting a workout check-in or a weight entry — and, just as
much, editing anything in Settings (gym/photo schedule, lock rule, app-lock
grace period) — does **not** call `runBackupIfDue()` directly.
`AppNotifier` instead sets a flag on `AppState`. Settings edits go through
this because they're backed-up data too: without this, changing your gym
schedule and nothing else wouldn't show up as "pending" anywhere in the
sync-status row, and wouldn't reach the pinned backup until some *other*,
unrelated trigger (a photo syncing, a workout logged) happened to fire —
`_persistSettings()`, the one method every settings-editing action already
funnels through, marks the flag on every call so nothing needs its own
special case.

```dart
// AppState.backupDirty — a real state field, not a private notifier
// field, specifically so the Settings sync-status row can watch it.
void _markBackupDirty() {
  if (!state.backupDirty) state = state.copyWith(backupDirty: true);
}

void flushBackupIfDirty() {
  if (!state.backupDirty) return;
  state = state.copyWith(backupDirty: false);
  unawaited(_backupService.runBackupIfDue());
}
```

`flushBackupIfDirty()` is called from two real boundaries, whichever
happens first:

- **Leaving the weight tracker screen** — `WeightTrackerScreen`'s
  `dispose()` (it's a `ConsumerStatefulWidget` specifically so it can hook
  this).
- **The app being backgrounded** — `AppNotifier.handleAppLifecycleChange()`
  on `AppLifecycleState.paused`, the same lifecycle callback that already
  drives the App Lock grace-period timer (see
  [`11-app-lock.md`](11-app-lock.md)). This is what catches a workout
  logged from the Timeline (which has no "leave this screen" moment of its
  own the way the weight tracker does) as well as a weight entry logged
  right before hitting the phone's home button instead of tapping back.

**Why not upload on every tap:** the local ObjectBox write happens
synchronously, before any of this — the data itself is never at risk
either way. What changes is only *how soon the Telegram copy catches up*.
Backing up on every single log/delete meant a burst of activity (logging
weight, then immediately logging a workout) fired multiple overlapping full
re-uploads for no benefit; deferring to a real boundary collapses a whole
burst into one upload, at the point where the user has actually stepped
away from editing.

**The remaining edge case, and why it's acceptable:** if the app process is
killed in the narrow window between a log/delete and the flush actually
completing (rather than gracefully backgrounded), `state.backupDirty`
doesn't survive — `AppState` is rebuilt fresh on the next launch, same as
everything else that isn't persisted. `AppNotifier._bootstrap()` calls
`runBackupIfDue()` unconditionally on every
cold launch specifically to close this gap: the very next time the app is
opened, everything gets backed up regardless of whether anything is
flagged dirty. Worst case, the entry sits un-backed-up until the app is
next opened — never lost locally, and this mirrors the same "eventually
consistent, backstopped by the next natural checkpoint" guarantee the app
already relies on for a failed photo upload.

### Concurrency: backups are serialized, not raced

Multiple triggers can decide to back up around the same moment — a photo
finishing its sync batch at the same time a weight-screen flush fires, say.
Two overlapping `_runBackup()` calls would both read the same
`settings.lastBackupMessageId`, then each try to unpin/delete whatever the
*other* one just pinned. `BackupService` guards against this by chaining
every call onto the previous one instead of letting them run concurrently:

```dart
Future<void> _inFlight = Future.value();

Future<void> runBackupIfDue() {
  final next = _inFlight.catchError((_) {}).then((_) => _runBackup());
  _inFlight = next;
  return next;
}
```

Every call still gets its own fresh backup (nothing is coalesced away or
skipped) — they just never execute at the same time as one another. The
`catchError((_) {})` on the previous link matters: without it, one failed
backup attempt would propagate its error through `.then()` and silently
cancel whatever was queued behind it, rather than letting the next attempt
still run.

## The backup write itself

1. Build the `BackupPayload` from current repository state.
2. `jsonEncode` → UTF-8 bytes → `CryptoService.encrypt()` → one `EncryptedBlob`.
3. `TelegramApi.sendDocument()` uploads it as `backup.json.bin` with caption
   `"FrameFlow backup — do not delete."`.
4. **Pin the new message before touching the old one** — so there is never a
   moment with zero valid backups pinned if anything fails partway through.
5. If a previous backup message existed (`settings.lastBackupMessageId`) and
   differs from the new one, unpin and delete it. Wrapped in its own
   try/catch — a failure to clean up the old message doesn't fail the backup
   itself, since the new one is already safely pinned by this point.

## Restore (fresh install / new phone)

`BackupService.restoreFromPinnedBackup({botToken, chatId, recoveryCode})`:

1. `TelegramApi.getChat()` → check for a pinned message with a document.
   Throws `NoBackupFoundException` if there isn't one.
2. Download it (`getFileDownloadUrl` + `downloadFile`).
3. `base64Decode(recoveryCode)` → key bytes →
   `CryptoService.decryptWithExplicitKey()`. A wrong code fails here with
   `WrongRecoveryCodeException` — see [`03-encryption.md`](03-encryption.md)
   for exactly how that's detected (GCM tag verification, not a separate
   check).
4. **Only after decryption succeeds**: persist the token/chat id/key to
   `SecureKeyStore`. Never write a recovery code that hasn't been proven to
   actually decrypt something.
5. `SettingsRepository.replaceForRestore()`, `FlowRepository.restoreAll()`,
   `PhotoRepository.restoreAll()`, `WorkoutLogRepository.restoreAll()`,
   `WeightEntryRepository.restoreAll()` — full replace of each table (see
   the repository-pattern note in [`02-data-model.md`](02-data-model.md)).
   Restored Flows get fresh ids; `FlowRepository.restoreAll()` returns
   backed-up id → new id, and photos/check-ins are re-linked through it.

Back in `AppNotifier.submitRestore()` (`lib/state/app_notifier.dart`), right
after `restoreFromPinnedBackup()` returns:

```dart
await _unlockRuleEngine.reevaluateMilestones();
```

This re-runs the milestone unlock check against the just-restored workout
log history *before* anything else happens. See
[`07-unlock-rules.md`](07-unlock-rules.md) for exactly why this line exists
— in short, a restored backup can be older than the milestone that was
actually reached, and this makes restore self-healing regardless.

Then `LegacyPlanMigration.run()`: for a version-1 backup (no Flows) it
converts the restored plan into a first Flow and ties every photo and
check-in to it; for a version-2 backup it only re-tags anything left
untagged. See [`15-flows.md`](15-flows.md).

## The onboarding path into restore

`AppNotifier.continueFromToken()` — after a successful token test, checks
whether the discovered chat already has a pinned backup
(`TelegramApi.getChat().pinnedMessage?.document`). If yes, routes to
`OnboardingStep.restorePrompt` (`OnboardingRestoreStep`,
`lib/features/onboarding/onboarding_restore_step.dart`) instead of straight
to a fresh Recovery Code. The user can either paste their old code
(`submitRestore()`) or choose "I don't have it — start fresh"
(`declineRestoreAndStartFresh()` → `_startFreshWithNewKey()`, which
generates a brand-new AES key and shows it as a new Recovery Code — the old
backup's photos become permanently undecryptable at that point, since the
old key is gone and was never written anywhere outside the user's own saved
copy).
