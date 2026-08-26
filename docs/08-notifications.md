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

## The three notification types

### Gym / Photo reminders — recurring, weekly

`scheduleGymReminders(weekdays, minutesOfDay)` /
`schedulePhotoReminders(weekdays, minutesOfDay)` loop all 7 weekday slots:
cancel the id if that day isn't selected, otherwise `zonedSchedule()` with
`matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime` — a true
recurring weekly alarm, not a one-shot that has to be re-scheduled every
week.

### Unlock alerts — one-shot, per photo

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

```dart
Future<void> rescheduleAllFromDb({required SettingsEntity settings, required List<PhotoEntity> allPhotos}) async {
  await scheduleGymReminders(settings.gymWeekdays, settings.gymTimeMinutesOfDay);
  await schedulePhotoReminders(settings.photoWeekdays, settings.photoTimeMinutesOfDay);
  for (final photo in allPhotos) {
    final isScheduledType = photo.lockRuleTypeSnapshot != LockRuleType.milestone.snapshotValue;
    if (isScheduledType && photo.isLocked) {
      await scheduleUnlockAlert(photo);
    }
  }
}
```

Called from exactly three places, all of which represent "the schedule may
have drifted out of sync with what's actually scheduled at the OS level":

1. **`AppNotifier._bootstrap()`** — every normal app launch. This closed a
   real gap: originally this was only called after onboarding or a
   settings edit, never on a plain relaunch, so a returning user whose
   alarms had been cleared by something (a device reboot the boot receiver
   didn't catch, a reinstall) would silently have no reminders until they
   next touched a schedule setting.
2. **After any schedule/lock-rule edit** in Settings.
3. **After a backup restore** (`AppNotifier.submitRestore()`).

Milestone photos are deliberately excluded from this loop — they're
event-driven (see [`07-unlock-rules.md`](07-unlock-rules.md)), not
schedule-driven, so there's nothing to reschedule for them here.
