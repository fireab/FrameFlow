# Backup & restore

There is no FrameFlow server. The backup mechanism is: serialize everything
except secrets, encrypt it with the same AES key used for photos, upload it
to the same Telegram chat, and pin it so it's always easy to find again.

## What gets backed up

`BackupPayload` (`lib/services/backup/backup_models.dart`) — three parts,
each with its own `*BackupItem` DTO with `toJson`/`fromJson`/`fromEntity`/`toEntity`:

- **`SettingsBackupItem`**: schedule, lock rule config, `trackingStartedAt`.
  Explicitly **excludes** `isOnboarded` (always `true` in a restored row,
  set directly in `toEntity()`) and the device-local notification catch-up
  timestamps (`lastGymCatchUpAt`/`lastPhotoCatchUpAt` — per-device state, not
  user configuration).
- **`PhotoBackupItem`** list: everything about each photo *except*
  `localPath` (device-specific, meaningless post-reinstall — a restored row
  always has `localPath == null`, meaning any unlocked photo gets fetched
  from Telegram on demand via `remoteFileId` the first time it's viewed; see
  [`03-encryption.md`](03-encryption.md)).
- **`WorkoutLogBackupItem`** list: the full workout log history, since
  the milestone lock rule depends on total count, not a snapshot.

The three BYOT secrets (bot token, chat id, AES key) are **structurally
absent** from this payload — there's no field for them anywhere in
`BackupPayload`. They're re-established through onboarding (token/chat id)
and the Recovery Code prompt (AES key) on restore, never round-tripped
through the backup file itself.

## When a backup runs

`BackupService.runBackupIfDue()` (`lib/services/backup/backup_service.dart`)
is called from two places:

1. `SyncQueue.onBatchHadSuccess` — after any sync batch that uploaded at
   least one photo.
2. `UnlockRuleEngine.onMilestoneUnlocked` — immediately when a milestone
   photo transitions from locked to unlocked (added specifically to close a
   staleness gap; see [`07-unlock-rules.md`](07-unlock-rules.md)).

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
   `WorkoutLogRepository.restoreAll()` — full replace of each table (see the
   repository-pattern note in [`02-data-model.md`](02-data-model.md)).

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
