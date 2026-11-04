# Notifications

Three kinds of local notification, all scheduled through
`flutter_local_notifications` + `timezone`. No push notifications, no
server — everything is a local OS alarm the app schedules for itself.

## Setup (`NotificationService.init()`)

Must run before any scheduling call, in this order:

1. **Timezone init first** — `tz_data.initializeTimeZones()` +
   `FlutterTimezone.getLocalTimezone()` + `tz.setLocalLocation()`. Easy to
   skip, and skipping it silently produces wrong-time notifications rather
   than an obvious error.
2. Three Android notification channels: `gym_channel`, `photo_channel`,
   `unlock_channel`.
3. Request `POST_NOTIFICATIONS` permission and exact-alarm permission.
   `_exactAlarmsGranted` is remembered — if the user denies exact alarms,
   every subsequent schedule call falls back to
   `AndroidScheduleMode.inexactAllowWhileIdle` rather than failing to
   schedule at all.

## Notification id bands (`lib/core/constants.dart`)

| Band | Range | Purpose |
|---|---|---|
| `gymNotificationIdBase` | 1–7 | One id per weekday, gym reminder |
| `photoNotificationIdBase` | 2000–2006 | One id per weekday, photo reminder |
| `gymCatchUpNotificationId` | 1900 | Fixed, the gym catch-up `.show()` |
| `photoCatchUpNotificationId` | 1901 | Fixed, the photo catch-up `.show()` |
| `dynamicNotificationIdStart` | 10000+ | Per-photo unlock alerts, allocated from `settings.nextNotificationId` |

Per-weekday ids exist so each day's reminder can be independently
scheduled/cancelled without touching the others (relevant since Progress
Photo Day is multi-select — up to 3 of the 7 photo-reminder ids can be
active at once).

## The notification types

### Flow reminders, reveal-day and Flow-complete alerts — one-shot

For a Flow with an end date (see [`15-flows.md`](15-flows.md)), gym and
photo reminders are **one-shot**, scheduled day by day only
`AppConstants.flowReminderHorizonDays` (14) ahead and never past the end
date — so they stop on their own when the Flow ends instead of repeating
weekly forever. The days come from the pure, unit-tested
`oneShotReminderDays()` (`lib/services/notifications/flow_reminder_plan.dart`);
each day's offset from today is its slot in the id band, so a given day
always reuses the same id. Because the horizon is short, `AppNotifier`
tops reminders up on the first resume of each day.

Alongside them: one **"Reveal day"** alert per remaining reveal date (09:00
on the day — photos themselves unlock at 00:00) and one **"Flow
complete"** alert the day after the end date. Times already past are
skipped rather than passed to `zonedSchedule`.

Id bands (`lib/core/constants.dart`): gym one-shots 3000+, photo one-shots
3100+, reveal alerts 3200–3263, Flow complete 3300.

### Gym / Photo reminders — recurring, weekly (converted plans only)

Still used for a Flow converted from the pre-Flows plan that has no end
date yet, exactly as before:

`scheduleGymReminders(weekdays, minutesOfDay)` /
`schedulePhotoReminders(weekdays, minutesOfDay)` loop all 7 weekday slots:
cancel the id if that day isn't selected, otherwise `zonedSchedule()` with
`matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime` — a true
recurring weekly alarm, not a one-shot that has to be re-scheduled every
week.

### Unlock alerts — one-shot, per photo (pre-Flows rules only)

Only for photos taken under the old `fixedDuration`/`fixedDate` rules.
Reveal-date photos are covered by the Reveal day alert instead. When a
Flow is stopped, the alerts of the photos it unlocked are cancelled.

- `fixedDuration`/`fixedDate` photos: `scheduleUnlockAlert(photo)` schedules
  a one-shot `zonedSchedule()` at the photo's known `unlockDate`. If that
  date has already passed by the time this runs (e.g. rescheduling after a
  long time away), it fires `showImmediateUnlockAlert()` instead —
  `zonedSchedule` rejects a time in the past outright.
- `milestone` photos: never scheduled ahead of time (there's no timestamp to
  schedule against until the threshold is met). `showImmediateUnlockAlert()`
  fires directly from `UnlockRuleEngine.onMilestoneUnlocked` the moment
  `reevaluateMilestones()` unlocks one. See
  [`07-unlock-rules.md`](07-unlock-rules.md).

### Catch-up reminders — the OEM background-restriction workaround

This is the one that needed real investigation. **Confirmed directly on a
Samsung OneUI device**: `adb shell dumpsys alarm` shows AlarmManager firing
the scheduled broadcast exactly on time, and the broadcast is logged as
delivered — but the notification never actually posts, evidenced by
`libbinder.IPCThreadState: Sending oneway calls to frozen process` in
logcat. Samsung's "Freecess" process-freezing system was the confirmed
cause. This is an OS-level restriction outside the app's control — no Dart
or manifest change fixes it.

**The mitigation**: `AppLifecycleSyncTrigger._catchUpDueReminders()`
(`lib/app/app_lifecycle_sync_trigger.dart`) runs on every app resume *and*
on `start()` (cold launch). For each of gym/photo: if today is a scheduled
day, today's scheduled time has already passed, and today's catch-up hasn't
already fired (`settings.lastGymCatchUpAt`/`lastPhotoCatchUpAt`, compared by
calendar day) — show the reminder immediately via `.show()` (not
`zonedSchedule`, since it needs to fire right now, not at some future time).

This is not a complete fix — a reminder whose scheduled alarm silently failed
still won't surface *until the user next opens the app*. It's a practical
mitigation, not a guarantee. The one thing genuinely outside the app's
control from here is the device's Battery settings — setting FrameFlow to
"Unrestricted" battery usage (rather than "Optimized") is the actual fix on
Samsung devices, and there's no way to force that programmatically; the app
can only ask for exact-alarm permission and hope.

## `rescheduleAllFromDb()` — the single idempotent resync point

`rescheduleAllFromDb({required FlowEntity? flow, required List<PhotoEntity> allPhotos})`
takes the **current** (Active or Upcoming) Flow, cancels every Flow alert
band, then:

- no current Flow → no reminders at all;
- current Flow without an end date (converted plan) → the weekly repeating
  reminders from that Flow's rhythm;
- otherwise → the Flow's one-shot reminders, reveal and complete alerts;

and finally schedules per-photo unlock alerts for locked photos taken
under the old fixed rules. `AppNotifier._rescheduleNotifications()` is the
one wrapper every caller uses.

It's called whenever "the schedule may have drifted out of sync with
what's actually scheduled at the OS level":

1. **`AppNotifier._bootstrap()`** — every normal app launch. This closed a
   real gap: originally this was only called after onboarding or a
   settings edit, never on a plain relaunch, so a returning user whose
   alarms had been cleared by something (a device reboot the boot receiver
   didn't catch, a reinstall) would silently have no reminders until they
   next touched a schedule setting.
2. **After any Flow change** — created, set up, edited, stopped
   (`AppNotifier._afterFlowChange()`).
3. **After a backup restore** (`AppNotifier.submitRestore()`).
4. **On the first resume of each day**, to top up the 14-day horizon and
   drop reminders once a Flow has ended.

The resume catch-up (below) also follows the Active Flow's rhythm, and
does nothing when no Flow is active.

Milestone photos are deliberately excluded from this loop — they're
event-driven (see [`07-unlock-rules.md`](07-unlock-rules.md)), not
schedule-driven, so there's nothing to reschedule for them here.
