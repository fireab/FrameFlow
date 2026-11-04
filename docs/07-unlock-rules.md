# Unlock rules

`lib/services/lock/unlock_rule_engine.dart` — `UnlockRuleEngine` and the
`LockRuleType` enum are the single source of truth for how a photo's
`unlockDate` gets computed and, for the milestone type, when it transitions
from locked to unlocked.

> **Since Flows:** new photos unlock on their Flow's **reveal dates**
> (`lockRuleTypeSnapshot = 'reveal'`) — see [`15-flows.md`](15-flows.md).
> The three types below now apply only to photos taken before Flows
> existed, and to new photos in a converted pre-Flows plan until the user
> gives it an end date. Workout check-ins no longer unlock new photos.

## The three types

Set once, globally, in settings (`SettingsEntity.lockRuleType`), but frozen
per-photo at capture time as `PhotoEntity.lockRuleTypeSnapshot` — so editing
the setting later never retroactively re-locks or unlocks an existing photo.

### `fixedDuration`

`unlockDate = capturedAt + settings.lockRuleFixedDurationDays` (default 30).
Computed once, immediately, at capture (`computeUnlockDate()`). Never
touched again after that — it's a real, stable timestamp from day one, so
this type has no staleness exposure at all (see the restore-staleness
section below for why that matters).

### `fixedDate`

Unlocks on the next occurrence of a preset day-of-month
(`fixedDateDayOfMonthPresets = [1, 15, null]`, where `null` means "last day
of the month"). `_nextDayOfMonthAfter()` computes the next qualifying date
strictly after `capturedAt`, rolling into the next month (and year, at a
December boundary) if the target day this month has already passed. Also
computed once, immediately, at capture — same stability as `fixedDuration`.

### `milestone`

`computeUnlockDate()` returns `null` for this type — there is no timestamp
to compute until the qualifying workout count is actually reached. Instead:

`currentCount()` is `WorkoutLogRepository`'s raw `box.count()` — and since
`WorkoutLogRepository` now enforces at most one entry per calendar day (see
[`13-workout-checkin.md`](13-workout-checkin.md)), this count is
effectively "how many distinct days has the user worked out," not "how many
times has the check-in button been pressed." That distinction matters: a
threshold of 12 means 12 separate days, and can no longer be reached by
tapping the button 12 times in one sitting.

```dart
bool isUnlocked(PhotoEntity photo) =>
    photo.unlockDate != null && !photo.unlockDate!.isAfter(DateTime.now());

Future<void> reevaluateMilestones() async {
  final currentCount = _workoutLogRepository.currentCount();
  final locked = _photoRepository.getLockedMilestonePhotos();
  for (final photo in locked) {
    final threshold = photo.milestoneThresholdSnapshot ?? 0;
    if (photo.workoutCountAtCapture + threshold <= currentCount) {
      photo.unlockDate = DateTime.now();
      await _photoRepository.update(photo);
      onMilestoneUnlocked?.call(photo);
    }
  }
}
```

Once `unlockDate` is set here, it's a normal past timestamp forever — the
engine never sets it back to `null`. `reevaluateMilestones()` only ever
iterates *still-locked* milestone photos, so calling it repeatedly is cheap
and idempotent (an already-unlocked photo is never touched again).

## Who calls `reevaluateMilestones()`

1. **`AppNotifier.logWorkout()`** — the primary trigger, every time the
   user taps "I worked out" on the Timeline, *and* today doesn't already
   have an entry (one check-in per calendar day — see
   [`13-workout-checkin.md`](13-workout-checkin.md) for that rule and why
   it exists; a repeat tap the same day is a no-op and doesn't reach this
   method's body at all). This method also marks the pending backup dirty
   regardless of whether a milestone actually unlocked this time — see
   [`06-backup-restore.md`](06-backup-restore.md) for when that flag
   actually gets flushed to the pinned backup.
2. **`AppNotifier._bootstrap()`** — every normal app launch, as a
   self-healing safety net (see below).
3. **`AppNotifier.submitRestore()`** — right after a backup restore
   completes, before the restored screen is even shown.

`onMilestoneUnlocked` (set in `service_locator.dart`) does two things when a
photo newly unlocks:

```dart
engine.onMilestoneUnlocked = (photo) {
  getIt<NotificationService>().showImmediateUnlockAlert(photo);
  unawaited(getIt<BackupService>().runBackupIfDue());
};
```

## The restore-staleness bug and its fix

**Symptom** (reported during testing): after restoring from a backup, a
photo that had already been unlocked showed as locked again, and stayed
locked until the user logged another workout.

**Root cause**: unlike `fixedDuration`/`fixedDate` photos, a milestone
photo's `unlockDate` isn't set until the exact moment the threshold is met —
and *before* this fix, that moment only triggered a notification, not a
backup. The next actual backup only happened whenever the *next* photo sync
batch ran. So the sequence was: capture a milestone photo → log enough
workouts to unlock it (no new backup yet, since nothing was synced) → no
further photo captured for a while → reinstall/restore → the pinned backup
on Telegram was still the *pre-unlock* version → the restored photo comes
back locked, exactly matching the old (stale) backup content. Nothing then
re-checked it, since restore didn't call `reevaluateMilestones()` at all —
so it stayed locked until the next `logWorkout()` call happened to trigger a
re-check.

**Fix, two parts**:

1. `onMilestoneUnlocked` now triggers `BackupService.runBackupIfDue()`
   immediately, not just after photo syncs — closing the staleness window at
   the source. A milestone unlock is backed up right away now.
2. `reevaluateMilestones()` is now called immediately after
   `restoreFromPinnedBackup()` *and* on every normal `_bootstrap()`. This
   makes the system self-healing regardless of cause: even if some other
   backup-staleness scenario nobody's thought of yet occurs, the restored
   (or just-loaded) workout log count is authoritative, and re-checking
   against it will always converge to the correct locked/unlocked state
   without requiring the user to do anything.

This is why "once unlocked, always unlocked" now holds even across a
restore: the fix isn't "make the backup slightly less stale" (which would
still leave a race), it's "make the system recompute correctly no matter how
stale the backup it started from was."
