# Workout check-in

The Timeline's "I worked out" affordance — the sole event source for the
milestone lock rule (see [`07-unlock-rules.md`](07-unlock-rules.md)) and an
input to the streak/monthly-progress-ring calculations. Originally just an
unrestricted button; now enforces one check-in per calendar day, with a
short undo window.

## Why one check-in per day

Logging multiple times in one sitting isn't just unrealistic — it actually
inflated the milestone counter, since `WorkoutLogRepository.currentCount()`
was a raw row count. A milestone threshold of 12 is meant to represent 12
separate days of working out; without this rule, a stray double-tap (or
someone deliberately gaming it) could unlock a milestone photo in one
sitting instead of over time. Capping to one entry per day fixes that at
the source — see [`07-unlock-rules.md`](07-unlock-rules.md) for how this
changes what `currentCount()` actually means.

`WorkoutLogRepository.logWorkout({DateTime? at})`
(`lib/services/storage/repositories/workout_log_repository.dart`):

```dart
Future<WorkoutLogEntity?> logWorkout({DateTime? at}) async {
  final loggedAt = at ?? DateTime.now();
  if (_entryOn(loggedAt) != null) return null;
  final entry = WorkoutLogEntity(loggedAt: loggedAt);
  entry.id = _box.put(entry);
  return entry;
}
```

Returns `null` without writing anything if the target day already has an
entry — the gate compares against whatever day is being logged (`at`,
defaulting to now), not hardcoded to "today," though in practice the only
real caller (`AppNotifier.logWorkout()`) never passes `at` at all.
`restoreAll()` (backup restore only) bypasses this gate entirely — a backup
taken before this rule existed may legitimately contain more than one
same-day entry, and restore must reproduce exactly what was backed up, not
filter it.

## Undo — 15 minutes to fix a wrong tap

```dart
const Duration workoutUndoWindow = Duration(minutes: 15); // lib/core/utils/workout_checkin_status.dart

Future<bool> undoTodaysEntry() async {
  final entry = getTodaysEntry();
  if (entry == null) return false;
  if (DateTime.now().difference(entry.loggedAt) > workoutUndoWindow) return false;
  _box.remove(entry.id);
  return true;
}
```

Undoing just deletes today's row — it doesn't need to touch
`UnlockRuleEngine` at all. Unlocks are one-way forever in this app (see
[`07-unlock-rules.md`](07-unlock-rules.md)'s "once unlocked, always
unlocked" invariant), so even if this check-in had, moments earlier, been
the one that crossed a milestone threshold and unlocked a photo, that photo
stays unlocked after the undo. There's nothing to re-lock.

## The button's three states

`WorkoutCheckinButton` (`lib/features/timeline/workout_checkin_button.dart`)
computes its state fresh on every rebuild — from `workoutLogsProvider` and
`DateTime.now()` — rather than running a live-ticking timer, matching how
the rest of the Timeline's "as of right now" text already works (e.g. the
"next unlock" stat). The pure decision logic is factored out for testing:

```dart
enum WorkoutCheckinStatus { notLoggedToday, loggedUndoable, loggedLocked }

WorkoutCheckinStatus computeWorkoutCheckinStatus({
  required DateTime? todaysLoggedAt,
  required DateTime now,
}) {
  if (todaysLoggedAt == null) return WorkoutCheckinStatus.notLoggedToday;
  return now.difference(todaysLoggedAt) <= workoutUndoWindow
      ? WorkoutCheckinStatus.loggedUndoable
      : WorkoutCheckinStatus.loggedLocked;
}
```

| Status | Look | Tap does |
|---|---|---|
| `notLoggedToday` | Panel background, accent `fitness_center` icon | `logWorkout()` |
| `loggedUndoable` | Solid accent background, white check icon | `undoWorkout()` |
| `loggedLocked` | Panel background, muted/grayed check icon | Nothing — a toast confirms "Already logged today" |

Since the state is recomputed on rebuild rather than ticked live, the exact
instant a button flips from `loggedUndoable` to `loggedLocked` depends on
whatever next causes the widget to rebuild (a provider emission, screen
navigation, app resume) rather than firing precisely at the 15-minute mark
— the same looseness the rest of the app already accepts for anything that
isn't a scheduled OS notification.

## Interaction with backup

Both `logWorkout()` and `undoWorkout()` mark the pending backup dirty
rather than pushing immediately — see "Deferred flush for workout/weight"
in [`06-backup-restore.md`](06-backup-restore.md) for when that actually
gets flushed to the pinned backup (leaving the weight screen or
backgrounding the app — the latter is what catches a workout check-in,
since the Timeline itself has no "leaving the screen" moment of its own).
