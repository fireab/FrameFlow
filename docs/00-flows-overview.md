# Flows overview — what happens, and when

This is the high-level companion to the numbered docs. Those explain *how*
each subsystem works; this one walks through the real-world scenarios —
what actually happens, in what order, and what triggers each step. No code
references here on purpose — if you want the mechanics behind any step, the
matching numbered doc is linked.

> **Flows:** everything below happens inside a **Flow** — one plan with a
> name, a start and an end date, its own gym/photo rhythm, and the reveal
> dates its photos unlock on. Only one Flow runs at a time; it completes
> on its own after its end date, or can be stopped early with a reason.
> Setup's "Set your rhythm" step is now "Create your first Flow", and
> photos unlock on reveal dates rather than the old per-photo lock rules.
> Full detail: [`15-flows.md`](15-flows.md).

## 1. First-time setup

*Trigger: opening the app for the very first time.*

```
Welcome screen
   │
   ▼
Connect your storage — paste a Telegram bot token, test it
   │
   ├── Chat already has a FrameFlow backup pinned?  ──► Restore prompt
   │       │                                              │
   │       │                                    paste old Recovery Code
   │       │                                              │
   │       │                                     ┌────────┴────────┐
   │       │                                 restores            "I don't have it"
   │       │                                 everything          → treated as
   │       │                                     │                 brand new
   │       │                                     ▼                     │
   │       │                              Straight to Timeline         │
   │       │                                                           ▼
   └── No existing backup ────────────────────────────────►  Generate a new key,
                                                                show Recovery Code
                                                                        │
                                                                "I've saved it" ✓
                                                                        │
                                                                        ▼
                                                          Set your rhythm (gym days,
                                                          photo days, lock rule)
                                                                        │
                                                                        ▼
                                                          Lock the app? Set a PIN,
                                                          or "Skip for now"
                                                                        │
                                                                        ▼
                                                                    Timeline
```

**What happens invisibly at the end of setup:** the app records *right now*
as the moment tracking started, schedules the first week of reminders, and
from this point on the app is fully usable. See
[`09-onboarding.md`](09-onboarding.md). If a PIN was set, it doesn't lock
you out immediately — the app only asks for it again the next time you
background it for longer than the grace period; see
[`11-app-lock.md`](11-app-lock.md). Restoring from an existing backup skips
this step entirely and drops you straight onto the Timeline, PIN-free —
you can turn App Lock on later from Settings.

## 2. A normal day: taking a progress photo

*Trigger: tapping the Camera tab and pressing the shutter.*

```
Tap shutter
   │
   ▼
Is today a scheduled photo day, and is there quota left today?
   │                                    │
   NO                                  YES
   │                                    │
Shutter stays dim,                      ▼
tap shows why it's blocked         Photo captured → full-screen
                                    preview: Discard or Save?
                                         │              │
                                     Discard          Save
                                         │              │
                                    thrown away,    compressed →
                                    nothing saved   encrypted →
                                                    written to disk →
                                                    queued for upload
                                                         │
                                                         ▼
                                                 "Saved. Waiting for
                                                  a connection..."
```

**What's decided right here, invisibly, at the moment of Save:** whether
this photo will unlock on a fixed date, after N days, or after N more
workouts — locked in permanently for *this* photo, even if the settings
change later. See [`04-capture-flow.md`](04-capture-flow.md) and
[`07-unlock-rules.md`](07-unlock-rules.md).

## 2b. What the Timeline's progress ring actually means

*Not a trigger-based flow — this recomputes fresh every time the Timeline
renders, from this month's gym/photo schedule plus what's actually logged.*

The ring is **this calendar month's completion percentage**, not a workout
count. Every day with at least one thing scheduled (gym and/or a photo) is
worth exactly 1 point:

- Only one thing scheduled that day → doing it earns the full point.
- Both scheduled the same day → each is worth 0.5, so doing both still caps
  at 1 point, never 2 — doing both isn't worth more than doing the one thing
  on a single-obligation day.

Days before you started tracking, and days after today, aren't counted in
the denominator at all. `computeMonthlyProgress()`
(`lib/features/timeline/activity_calendar_data.dart`) is the pure function
behind this, with its own unit tests covering every combination above.

## 3. Behind the scenes: what happens after you close the app

*Trigger: nothing you do directly — this runs on its own.*

There isn't one moment sync happens — there are three automatic
opportunities, because relying on just one isn't reliable enough on real
phones, plus a manual one if you don't want to wait:

| When | What fires |
|---|---|
| The instant you tap Save | An immediate upload attempt, right away, no waiting |
| The moment your phone regains a connection | If anything's still pending, it retries immediately |
| Every time you open the app | Same — catches anything that failed while you were away |
| Roughly every 15 minutes, in the background | A backstop, in case none of the above happened |
| You tap the sync row at the bottom of Settings | Same as any other sync attempt, just on demand — see below |

Settings shows a live status: how many photos are still waiting to upload,
whether anything else (a workout/weight entry, or a settings change like
your schedule) is waiting on its backup, and how long ago the last backup
pinned successfully. Tapping it tries right now — or tells you you're
offline instead of pretending to try. If there's genuinely nothing
pending, the row shows "All synced" and isn't tappable at all — there'd be
nothing for a tap to do.

Once a photo actually uploads successfully: its local copy is deleted from
your phone (Telegram now holds the only copy), and — if this was the photo
that finished a batch — a fresh backup snapshot of your settings and photo
history gets uploaded and pinned too, quietly, no notification for that
part. See [`05-sync.md`](05-sync.md) and [`06-backup-restore.md`](06-backup-restore.md).

**Logging a workout or a weight entry doesn't wait for a photo to sync
first** — but it doesn't push a backup on the literal instant you log it,
either. It's saved to your phone right away regardless (that part is never
in question), and the backup snapshot catches up the moment you leave the
weight screen or background the app, whichever happens first — so a burst
of edits (log weight, then log a workout) collapses into one upload instead
of firing one per tap. See [`06-backup-restore.md`](06-backup-restore.md)
for the full reasoning.

**If an upload fails** (no signal, Telegram hiccup, whatever): nothing is
lost — it just waits and tries again later, waiting a little longer each
time it fails, forever. It never gives up and never asks you to retry
manually.

## 4. When a photo actually unlocks

*Trigger depends on the lock rule you picked for that photo.*

- **Fixed number of days / fixed calendar date** — nothing to trigger, it's
  just time passing. The moment that date arrives, a notification appears
  ("A progress photo is ready to view") — this was scheduled the moment you
  captured the photo.
- **Workout milestone** — the moment you tap "I worked out" enough times to
  cross the threshold you set, that specific photo unlocks *immediately* —
  no waiting for a scheduled time, and a notification fires right then, not
  later.

Either way, once unlocked, opening that photo triggers a decrypt-and-display
that happens on the spot — see [`03-encryption.md`](03-encryption.md) for
what "unlocked" actually means at the storage level, and where the photo's
bytes come from at that moment (your phone, if it hasn't synced yet, or a
fetch from Telegram if it has).

**From there, saving a copy to your phone's own gallery is one tap** — a
download icon in the full-screen photo view, or a "Download all" action
above the Gallery grid if you want every unlocked photo at once. This is
the one place a decrypted photo is written to disk in plain form — a
deliberate choice, since you already have full plaintext access to it
on-screen at that moment. See [`14-photo-export.md`](14-photo-export.md).

## 5. Reinstalling / losing your phone

*Trigger: fresh install, onboarding again, same Telegram bot.*

```
Onboard again with the same bot token
   │
   ▼
App notices this chat already has a backup pinned
   │
   ▼
You type in your Recovery Code
   │
   ├── Wrong code → clear error, nothing restored, try again
   │
   └── Right code → your settings, full photo history (locked/unlocked
       state included), and workout log are all rebuilt on this device
                   │
                   ▼
       The app immediately double-checks: does your restored workout
       history mean a photo should be unlocked that the backup itself
       hadn't caught up to yet? If so, it fixes that right here, before
       you even see the Timeline.
                   │
                   ▼
              Timeline, as if you'd never left
```

Individual photo *images* aren't re-downloaded during this step — only the
metadata (what exists, what's locked, what's not) comes back immediately.
The actual image bytes for an unlocked photo get fetched from Telegram the
first time you actually open it, same as normal. See
[`06-backup-restore.md`](06-backup-restore.md).

## 6. Reminders — gym time, photo time

*Trigger: the schedule you set during onboarding or in Settings.*

The straightforward path: your phone's OS wakes up at the exact time you
picked and shows the reminder, every week, on the days you selected.

**The messy real-world path, and why it's handled specially:** some phones
(confirmed on Samsung devices during development) silently swallow that
scheduled notification under certain background-restriction states — the
alarm fires exactly on time at the OS level, but nothing visibly appears.
There's no way to fix that from inside the app. So as a safety net: every
time you open FrameFlow, it checks "was today's gym/photo time already due,
and did I actually show you that reminder today?" — if the answer is "due,
but not shown," it shows it right then, immediately, instead of leaving you
to wonder why it never came. See [`08-notifications.md`](08-notifications.md).

## 7. Logging your weight

*Trigger: tapping the weight icon on the Timeline.*

```
Tap the weight icon (next to the workout icon, top of Timeline)
   │
   ▼
Weight tracker screen: latest reading, trend chart, history list
   │
   ▼
Tap "Log weight"
   │
   ▼
Type a number, pick kg or lb
   │
   ▼
Save → timestamped right now, no date/time picker anywhere in this flow,
   saved to your phone instantly
   │
   ▼
Tap back to Timeline, or background the app → backed up to Telegram then
```

Whichever unit you just picked becomes the new default for next time and
for how the chart/history display everything already logged — there's no
separate unit setting to keep in sync with it. See
[`12-weight-tracker.md`](12-weight-tracker.md).

## 7b. Checking in a workout

*Trigger: tapping the workout icon on the Timeline.*

```
Not logged today → tap → logged, milestone/streak progress updates
   │
   ▼
Logged, within 15 minutes → button turns into an undo control
   │                                  │
   │                          tap again → undone, back to "not logged today"
   ▼
15 minutes pass → locked in for today, tapping just confirms "already logged"
```

Only one check-in counts per calendar day, even if you tap more than once —
this isn't just to stop clutter, it's what makes a "12 workouts" milestone
mean 12 separate days rather than 12 button presses. See
[`13-workout-checkin.md`](13-workout-checkin.md).

## 8. Locking the app while you're away

*Trigger: App Lock turned on (during onboarding or later in Settings), then
the app gets backgrounded past your configured grace period.*

```
App backgrounded
   │
   ▼
Timer starts (only counts real backgrounding — a quick notification-shade
pull or an incoming call overlay doesn't count)
   │
   ▼
You come back before the grace period (default 2 min, configurable 1–15) ──► straight back in, no prompt
   │
   ▼
You come back after the grace period
   │
   ▼
Lock screen: enter your 4-digit PIN
   │
   ├── Correct → straight back in
   │
   └── Forgot it → "Forgot PIN?" → paste your Recovery Code → set a brand
       new PIN, right there, no reinstall, no waiting
```

The PIN is deliberately unrelated to your photos' actual encryption key —
forgetting it is always recoverable in-app, and can never become a second
way to lose access to your data. See [`11-app-lock.md`](11-app-lock.md) for
the full design reasoning.
