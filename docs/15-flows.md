# Flows

A **Flow** is one plan: a name, a purpose, an optional expected result, a
start and end date, its own gym and photo rhythm, and the **reveal dates**
on which its photos unlock. The user always works inside one Flow at a
time; finished Flows stay as history.

Flows replaced the original single global plan, where the gym/photo
schedule and lock rule lived in `SettingsEntity` and ran forever. Those
settings fields still exist, but only to convert a pre-Flows install or
backup into a first Flow (see "Existing users" below).

## Data — `FlowEntity`

`lib/services/storage/entities/flow_entity.dart`, read and written through
`FlowRepository` (`lib/services/storage/repositories/flow_repository.dart`).

| Field | Meaning |
|---|---|
| `name`, `purpose` | Required when creating a Flow |
| `expectedResult` | Optional |
| `startDate`, `endDate` | Local midnight. `endDate` is null only for a converted pre-Flows plan until the user sets one |
| `revealDayKeys` | Reveal days as `yyyymmdd` ints (e.g. `20261104`), sorted, last one = end date. Day keys rather than timestamps so a reveal can't drift across DST or time-zone changes |
| `gymWeekdaysMask`, `gymTimeMinutesOfDay` | Gym rhythm (bit 0 = Sunday) |
| `photoWeekdaysMask`, `photoTimeMinutesOfDay`, `maxPhotosPerDay` | Photo rhythm, up to 3 photo days a week |
| `stoppedAt`, `stopReason` | Set when the user stops the Flow early; a reason is always required |
| `archivedAt` | Archive flag, independent of status |

`PhotoEntity.flowId` and `WorkoutLogEntity.flowId` tie each photo and
check-in to its Flow (0 = from before Flows existed, until converted).

## Status is calculated, never stored

`flowStatusOn(flow, now)` in `lib/services/flows/flow_status.dart`:

```
Upcoming ──(start date)──► Active ──(day after end date)──► Completed ──► Archived
                             │
                             └──(user stops early, with a reason)──► Stopped ──► Archived
```

- **Active** runs from the start date *through* the end date.
- **Completed** starts the day after the end date, and only then — a Flow
  can't be marked completed early. Because it's derived from the dates, it
  happens even if the app is never opened.
- **Stopped** wins over the dates once `stoppedAt` is set.
- **Archived** is `archivedAt != null` on top of Completed or Stopped. An
  Active Flow must be stopped before it can be archived; archiving can be
  undone.

Only one Flow can be **Active or Upcoming** at a time
(`isCurrentFlow`). "Start a new Flow" is offered only when there is none.

## Reveal dates

Pure rules in `lib/services/flows/reveal_dates.dart`, fully unit-tested:

- **How many:** `maxRevealCount` = 1 per 2 weeks of Flow length (start and
  end day both counted), never fewer than 1. 30 days → 2, 90 → 6, 180 → 12.
- **End date always counts:** picking 3 means 2 reveals in between plus the
  end date.
- **Placement:** `spreadRevealDates` spreads them evenly; the user can then
  move any but the last. `validateRevealDates` enforces: inside the Flow,
  in order, last = end date, at most the maximum, and at least 2 weeks per
  reveal period (from the start, or the previous reveal).
- **Minimum Flow length:** 7 days. A Flow under 2 weeks has only its end
  date as a reveal.
- **Which reveal unlocks a photo:** `unlockDateForCapture` — the first
  reveal date strictly after the capture day, at 00:00. A photo taken on a
  reveal day waits for the next one; one taken on the end date unlocks when
  the Flow completes, the day after.

The unlock date is computed once, at capture (`CaptureFlowService`), and
stored on the photo with `lockRuleTypeSnapshot = 'reveal'`.

## Confirming Stop and Archive with the PIN

Both are confirmed with the app-lock PIN (`lib/features/flows/confirm_with_pin.dart`):
**Stop** asks for the required reason (its warning) and then the PIN;
**Archive** shows a warning and then the PIN. Unarchive needs neither. With
no PIN set, the user is asked to set one first — which also turns on App
Lock — and then confirms with it.

## Lifecycle changes — `FlowService`

`lib/services/flows/flow_service.dart` (DB only; `AppNotifier` reschedules
notifications afterwards):

- `stopFlow(flow, reason)` — refuses an empty reason, records
  `stoppedAt`/`stopReason`, and unlocks every still-locked photo of the
  Flow right away (its later reveal dates will never come).
- `capUnlocksAtCompletion(flow)` — no photo of a Flow stays locked past its
  completion; runs whenever the end date is set or changed.
- `archive` / `unarchive`.

## Editing a running Flow

On the Flow details screen (`lib/features/flows/flow_details_screen.dart`):

- Edits go into a draft and are only written by **Save changes** (the
  button is disabled while nothing has changed). Leaving with unsaved
  edits asks "Discard changes?".

- Name, purpose and expected result: editable.
- Start date: locked.
- End date: can only move later (never into the past).
  `revealsAfterExtendingEnd` keeps the old end as a reveal when the new end
  is 2+ weeks later, otherwise replaces it.
- Reveal dates: future ones can be added, within the rules above.
- Gym/photo rhythm: editable; at least one photo day must stay.
- Photos already taken keep their unlock date (except the completion cap).

## What follows the current Flow

| Area | Behaviour |
|---|---|
| Camera | Allowed only during an Active Flow, on its photo days, within its daily limit (`checkCaptureAvailability`). With no current Flow the shutter is replaced by "Start a new Flow" |
| Workout check-in | Recorded against the Active Flow; refused with none |
| Timeline | Header card (name, status, progress, next reveal); gallery, ring, streak and calendar cover the displayed Flow only (current, else the latest) |
| Reminders | See [`08-notifications.md`](08-notifications.md) |
| Backup | See [`06-backup-restore.md`](06-backup-restore.md) |

## UI map

| Screen | File |
|---|---|
| Create-a-Flow wizard (onboarding + "Start a new Flow") | `lib/features/flows/flow_wizard.dart`, hosted by `flow_setup_screens.dart` and `onboarding_rhythm_step.dart` |
| Finish setup of a converted Flow (end date + reveals only) | `FlowWizard.finishSetup` via `FinishFlowSetupScreen` |
| Timeline header card | `lib/features/flows/flow_header_card.dart` |
| Flow details (edit, stop, archive) | `lib/features/flows/flow_details_screen.dart` |
| Stop dialog (required reason) | `lib/features/flows/stop_flow_dialog.dart` |
| All Flows (current, past, archived) | `lib/features/flows/flows_list_screen.dart` |
| A past Flow's photos | `lib/features/flows/flow_photos_screen.dart` |

Settings has a "Your Flows" row instead of the old schedule and lock-rule
editors.

## Existing users (pre-Flows installs and backups)

`LegacyPlanMigration` (`lib/services/flows/legacy_plan_migration.dart`)
runs at startup, after a restore and after onboarding. If there is no Flow
yet, it turns the old settings into **"My first Flow"** — starting on the
earliest day anything was logged, with the same gym/photo rhythm and no
end date — and ties every untagged photo and check-in to it. It's
idempotent and finishes an interrupted run on the next launch.

Until the user sets an end date (the Timeline card prompts for it), the
converted Flow keeps the old lock rule for new photos and the old weekly
reminders. Setting an end date switches it to reveal dates and caps every
older photo's unlock at the Flow's completion; older photos otherwise keep
the unlock date they were saved with.
