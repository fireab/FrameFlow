# Backup & restore

There is no FrameFlow server. The backup mechanism is: serialize everything
except secrets, encrypt it with the same AES key used for photos, upload it
to the same Telegram chat, and pin it so it's always easy to find again.

## What gets backed up

`BackupPayload` (`lib/services/backup/backup_models.dart`) — four parts,
each with its own `*BackupItem` DTO with `toJson`/`fromJson`/`fromEntity`/`toEntity`:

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
is called from three places:

1. `SyncQueue.onBatchHadSuccess` — after any sync batch that uploaded at
   least one photo.
2. `UnlockRuleEngine.onMilestoneUnlocked` — immediately when a milestone
   photo transitions from locked to unlocked (added specifically to close a
   staleness gap; see [`07-unlock-rules.md`](07-unlock-rules.md)).
3. **`AppNotifier.logWorkout()` / `logWeight()` / `deleteWeightEntry()`** —
   fired directly, right after the local write, rather than waiting for
   either of the above. **Why this exists:** before this was added, a
   workout check-in or weight entry only reached the pinned backup whenever
   the *next* photo happened to sync (or a milestone happened to unlock) —
   which, on a day with no new photo, could be hours or simply never. Data
   that was already safely written to the local ObjectBox store would still
   be lost for good if the app's data got cleared (or the phone lost) inside
   that window, since it had never actually left the device. Logging or
   deleting either kind of entry now backs up immediately, closing that gap
   the same way `onMilestoneUnlocked` already closed it for milestone
   unlocks (see [`07-unlock-rules.md`](07-unlock-rules.md) for that original
   fix — this is the same fix pattern applied everywhere else user data can
   change outside a photo sync).

It no-ops silently if BYOT onboarding hasn't completed yet (no token/chat id
in secure storage).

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
5. `SettingsRepository.replaceForRestore()`, `PhotoRepository.restoreAll()`,
   `WorkoutLogRepository.restoreAll()`, `WeightEntryRepository.restoreAll()`
   — full replace of each table (see the repository-pattern note in
   [`02-data-model.md`](02-data-model.md)).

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
