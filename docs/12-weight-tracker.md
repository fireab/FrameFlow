# Weight tracker

A simple body-weight log, separate from the photo/workout tracking the rest
of the app is built around. Not in the original SRS — added later, on
request, as a lightweight companion metric.

## Data model

`WeightEntryEntity` (`lib/services/storage/entities/weight_entry_entity.dart`) —
one row per reading, same "history, not a mutable running value" shape as
`WorkoutLogEntity`:

| Field | Type | Notes |
|---|---|---|
| `loggedAt` | `DateTime` | Always "now" at the moment of logging — there's no manual date/time entry anywhere in the UI. |
| `value` | `double` | Stored exactly as typed, in `unit` — **never pre-converted**. |
| `unit` | `String` | `'kg'` \| `'lb'`, whatever the user actually picked when logging this specific entry. |

Storing the as-entered unit per row (rather than always converting to a
canonical unit up front) means a user who logs a few entries in kg, switches
to lb, then switches back, never loses precision to a round-trip conversion
— the raw entered numbers are preserved forever, and conversion only ever
happens at display time (`convertWeight()`,
`lib/core/utils/weight_conversion.dart`).

`WeightEntryRepository` (`lib/services/storage/repositories/weight_entry_repository.dart`)
follows the exact same shape as `WorkoutLogRepository`: `addEntry()`,
`deleteEntry()`, `getAll()` / `getAllForBackup()`, `restoreAll()` (full
replace, backup-restore only), `watchAll()`.

## The display-unit preference

`SettingsEntity.weightUnit` (`'kg'` default) controls two things: what unit
new entries default to in the add-entry sheet, and what unit the chart/list
convert every historical entry to for display. It's **not** a separate
Settings toggle — `AppNotifier.logWeight()` sets it as a side effect of
whatever unit you just picked:

```dart
Future<void> logWeight(double value, String unit) async {
  await _weightEntryRepository.addEntry(value: value, unit: unit);
  await setWeightUnit(unit);   // whatever you just logged in becomes the new default
  unawaited(_backupService.runBackupIfDue());
}
```

The reasoning: asking "what unit do you want to log/see this in?" twice (once
as a standalone setting, once every time you log) would be redundant friction
for a preference this minor — the natural signal of "which unit did they just
use" is enough.

## UI

- **Timeline entry point** — an icon-only circular button
  (`WeightTrackerEntryButton`, `lib/features/weight/weight_tracker_entry_button.dart`)
  sits next to the workout check-in button, directly under the "Timeline"
  title/photo-count block. Both buttons are icon-only by request, with a
  `Tooltip` carrying the label for accessibility/long-press discovery.
- **`WeightTrackerScreen`** (`lib/features/weight/weight_tracker_screen.dart`) —
  pushed full-screen. Shows:
  - The latest reading, a delta badge against the previous entry (▼ blue if
    down, ▲ red if up, — gray if flat within 0.05), and `WeightChart`.
  - A "Log weight" button opening `showAddWeightSheet()` — a bottom sheet
    with just a numeric field and a kg/lb segmented toggle. No date/time
    field exists anywhere in this flow; the timestamp is always `DateTime.now()`
    at save time, matching the workout check-in's "auto-tracked, not
    manually entered" precedent.
  - A history list, newest first, each row deletable (with a confirm dialog
    — deleting historical data is more consequential than, say, turning off
    App Lock, so unlike that flow this one does confirm).
- **`WeightChart`** (`lib/features/weight/weight_chart.dart`) — a hand-rolled
  `CustomPainter` line chart, not a charting package dependency. Matches the
  app's existing pattern of building its own small visualizations (the
  milestone ring's `SweepGradient`, the compare slider's
  `LayoutBuilder`/`GestureDetector` pair) rather than pulling in `fl_chart`
  for one line series. Renders a gradient-filled line with a dot per entry;
  a near-flat series (all values within 1 unit of each other) gets an
  artificially widened y-axis so it doesn't collapse to a line hugging one
  edge.

## Backup

`WeightEntryBackupItem` is included in `BackupPayload` alongside photos and
workout logs — see [`06-backup-restore.md`](06-backup-restore.md) for the
full payload shape.

Logging or deleting a weight entry doesn't push a backup immediately — it
marks the pending backup "dirty" and the actual upload happens at the next
real boundary: leaving the weight tracker screen, or the app being
backgrounded, whichever comes first (`WeightTrackerScreen.dispose()` /
`AppNotifier.handleAppLifecycleChange()`). See "Deferred flush for
workout/weight" in [`06-backup-restore.md`](06-backup-restore.md) for the
full design and why it's not just "upload on every tap" — in short, the
local write is instant and never at risk either way; deferring just avoids
firing a redundant full re-upload (and a possible race) for every keystroke
of a session where you log a few entries in a row.
