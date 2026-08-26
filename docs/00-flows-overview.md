# Flows overview — what happens, and when

This is the high-level companion to the numbered docs. Those explain *how*
each subsystem works; this one walks through the real-world scenarios —
what actually happens, in what order, and what triggers each step. No code
references here on purpose — if you want the mechanics behind any step, the
matching numbered doc is linked.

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
                                                                    Timeline
```

**What happens invisibly at "Finish setup":** the app records *right now* as
the moment tracking started, schedules the first week of reminders, and
from this point on the app is fully usable. See
[`09-onboarding.md`](09-onboarding.md).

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

## 3. Behind the scenes: what happens after you close the app

*Trigger: nothing you do directly — this runs on its own.*

There isn't one moment sync happens — there are three separate opportunities,
because relying on just one isn't reliable enough on real phones:

| When | What fires |
|---|---|
| The instant you tap Save | An immediate upload attempt, right away, no waiting |
| The moment your phone regains a connection | If anything's still pending, it retries immediately |
| Every time you open the app | Same — catches anything that failed while you were away |
| Roughly every 15 minutes, in the background | A backstop, in case none of the above happened |

Once a photo actually uploads successfully: its local copy is deleted from
your phone (Telegram now holds the only copy), and — if this was the photo
that finished a batch — a fresh backup snapshot of your settings and photo
history gets uploaded and pinned too, quietly, no notification for that
part. See [`05-sync.md`](05-sync.md) and [`06-backup-restore.md`](06-backup-restore.md).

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
