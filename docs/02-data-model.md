# Data model

Three ObjectBox entities, all under `lib/services/storage/entities/`. No
other persisted tables exist. Codegen (`objectbox.g.dart`, `objectbox-model.json`)
is produced by `dart run build_runner build` — run this after adding, removing,
or retyping any `@Entity()` field.

## `SettingsEntity` — singleton row

One row ever exists, whatever id ObjectBox happens to assign it on first
insert. **`SettingsRepository` never hardcodes an id** — ObjectBox rejects an
explicit non-zero id on a box's very first insert (it hasn't been claimed by
the box's own auto-increment sequence yet), so every read/write there looks
up the real existing row's id first and only falls back to auto-assign
(`id = 0`) when none exists.

| Field | Type | Notes |
|---|---|---|
| `profileName` | `String` | |
| `gymWeekdaysMask` / `photoWeekdaysMask` | `int` | Bitmask, bit 0 = Sunday .. bit 6 = Saturday. Photo mask allows up to 3 bits set (enforced in `AppNotifier.togglePhotoWeekday`, not at the storage layer). |
| `gymTimeMinutesOfDay` / `photoTimeMinutesOfDay` | `int` | Minutes since midnight. |
| `maxPhotosPerDay` | `int` | Capture cap; see the self-heal note below. |
| `lockRuleType` | `String` | `'fixedDuration'` \| `'fixedDate'` \| `'milestone'` — see [`07-unlock-rules.md`](07-unlock-rules.md). |
| `lockRuleFixedDurationDays` | `int?` | |
| `lockRuleFixedDayOfMonthPresetIndex` | `int?` | Index into `[1, 15, null]` (null = last day of month). |
| `lockRuleMilestoneThreshold` | `int?` | Workout count needed to unlock a milestone photo. |
| `isOnboarded` | `bool` | |
| `nextNotificationId` | `int` | Atomic counter for unlock-alert ids, starts at 10000 (clear of the fixed gym/photo id bands — see [`08-notifications.md`](08-notifications.md)). |
| `lastBackupMessageId` / `lastBackupAt` | `int?` / `DateTime?` | Set by `BackupService`. |
| `lastGymCatchUpAt` / `lastPhotoCatchUpAt` | `DateTime?` | Device-local bookkeeping for the app-resume catch-up notification check. Deliberately excluded from backups — this is per-device state, not user configuration. |
| `trackingStartedAt` | `DateTime?` | Set once at onboarding completion. Drives the Activity calendar's "ignore dates before the app was in use" behavior. |

**Self-heal on read**: `SettingsRepository._normalized()` fixes up rows that
predate a field's existence. ObjectBox deserializes a missing `int` field as
raw `0`, not the Dart constructor's default — so a row saved before
`maxPhotosPerDay` existed loads as `0`, which combined with
`capturedToday >= maxPhotosPerDay` would block every capture for existing
users. `_normalized()` detects `maxPhotosPerDay < 1` and corrects it to `1`,
persisting the fix on first read. Any future field with a
required-positive-default should follow the same pattern. (Nullable
`DateTime?` fields like `trackingStartedAt` don't have this problem — they
correctly deserialize as `null`, not a false zero.)

## `PhotoEntity`

| Field | Type | Notes |
|---|---|---|
| `localPath` | `String?` | Path to the local `.bin`. `null` once upload succeeds and the local copy is deleted (see [`05-sync.md`](05-sync.md)) — from then on `remoteFileId` is the only way to fetch it. |
| `remoteFileId` / `remoteFileUniqueId` / `remoteMessageId` | `String?` / `String?` / `int?` | Telegram references, set on successful upload. |
| `capturedAt` | `DateTime` | |
| `unlockDate` | `DateTime?` | `null` for a still-locked milestone photo — there's no timestamp to compute until the qualifying workout count is reached. Fixed-duration/fixed-date photos get a real value immediately at capture. `isLocked` is computed purely from this field (see below). |
| `isUploaded` / `uploadAttempts` / `nextAttemptAt` / `lastError` | sync bookkeeping | Written by `SyncQueue`. |
| `workoutCountAtCapture` | `int` | Snapshot of the workout count at capture time — needed to evaluate the milestone rule (`workoutCountAtCapture + threshold <= currentCount`) without a mutable running counter. |
| `lockRuleTypeSnapshot` | `String` | Frozen at capture time so a later settings edit never retroactively re-locks or unlocks an existing photo. |
| `milestoneThresholdSnapshot` | `int?` | Frozen for the same reason, milestone type only. |
| `notificationId` | `int` | Pre-allocated id for this photo's unlock-alert notification (fixed-duration/date types only; milestone unlocks fire immediately instead of being scheduled). |

```dart
bool get isLocked => unlockDate == null || unlockDate!.isAfter(DateTime.now());
```

This is the single source of truth for lock state everywhere in the app —
gallery tiles, the Compare/Slideshow filters, notification scheduling, all
of it just check `photo.isLocked`. There is no separate "unlocked" flag to
drift out of sync with `unlockDate`.

## `WorkoutLogEntity`

One row per logged workout — deliberately a history, not a mutable counter.
The current count is always `WorkoutLogRepository.currentCount()` (a live
`box.count()`), never a field that could drift.

| Field | Type | Notes |
|---|---|---|
| `loggedAt` | `DateTime` | |
| `source` | `String` | Always `'manualCheckIn'` today — the only entry point is the Timeline's "I worked out" button. Kept as a field so a future event source (e.g. a notification action) could be added without a migration. |

## Repository pattern

Each entity has a matching repository under
`lib/services/storage/repositories/` that's the *only* code allowed to touch
its `Box<T>` directly. Two conventions worth knowing:

- `.watch()` is built on `Box.query().watch(triggerImmediately: true)`, not
  `Box.query().build().watch()` — the watch call belongs on the
  `QueryBuilder`, before `.build()`.
- `PhotoRepository.restoreAll()` / `WorkoutLogRepository.restoreAll()` (used
  only by the backup-restore flow) call `_box.removeAll()` then
  `_box.putMany(entries)` — a full replace, not a merge. This is correct for
  a fresh-install restore where there's nothing to merge with, but would be
  wrong to reuse for any future "merge two devices' data" feature.
