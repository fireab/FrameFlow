# FrameFlow documentation

FrameFlow is a serverless, privacy-focused fitness progress-photo tracker.
Users capture progress photos on a schedule; photos are encrypted on-device
and stored in the user's own private Telegram chat (BYOT — Bring Your Own
Telegram), then stay time-locked (by duration, calendar date, or workout-count
milestone) until the app allows them to be viewed. There is no FrameFlow
backend server anywhere in this system.

This folder documents how the app is actually built and how each subsystem
behaves. It reflects the real code, not the original plan — where the two
differ, the code is what's documented.

## Reading order

Start with the high-level flow overview, then go as deep as you need:

0. [`00-flows-overview.md`](00-flows-overview.md) — **start here.** What
   happens and when, for every major real-world scenario (setup, capturing
   a photo, sync, unlocking, reinstalling, reminders) — no code, just the
   sequence of events.
1. [`01-architecture.md`](01-architecture.md) — layers, dependency injection, state management, folder structure
2. [`02-data-model.md`](02-data-model.md) — the three persisted entities and what each field means
3. [`03-encryption.md`](03-encryption.md) — the crypto primitives and exactly when encrypt/decrypt happen
4. [`04-capture-flow.md`](04-capture-flow.md) — shutter tap → save/discard confirmation → encrypted file on disk
5. [`05-sync.md`](05-sync.md) — how photos get from the device to Telegram
6. [`06-backup-restore.md`](06-backup-restore.md) — settings/metadata backup, and the reinstall recovery flow
7. [`07-unlock-rules.md`](07-unlock-rules.md) — the three lock rule types and the milestone-persistence fix
8. [`08-notifications.md`](08-notifications.md) — local notification scheduling and the OEM background-restriction workaround
9. [`09-onboarding.md`](09-onboarding.md) — the onboarding screen flow, step by step
10. [`10-telegram-integration.md`](10-telegram-integration.md) — the Telegram Bot API surface FrameFlow actually uses
11. [`11-app-lock.md`](11-app-lock.md) — the offline PIN gate, why it's structurally separate from the encryption key, and forgot-PIN recovery
12. [`12-weight-tracker.md`](12-weight-tracker.md) — the body-weight log: data model, hand-rolled chart, and its own backup wiring
13. [`13-workout-checkin.md`](13-workout-checkin.md) — the one-check-in-per-day rule, the 15-minute undo window, and why it's a correctness fix, not just UX
14. [`14-photo-export.md`](14-photo-export.md) — downloading an unlocked photo (single or all-at-once) to the device's own gallery, and why that's a deliberate exception to "decrypted bytes never touch disk"
15. [`15-flows.md`](15-flows.md) — Flows: one plan with a start and end, reveal dates, status (Upcoming/Active/Completed/Stopped/Archived), editing limits, and how pre-Flows installs and backups are converted
16. [`16-data-spaces.md`](16-data-spaces.md) — one database per recovery key: starting fresh never mixes with or deletes an earlier setup, and an old code reopens its data

The high-level doc (0) and the deep-dive docs (1–16) cover the same ground
from opposite directions — read 0 for "what happens," read 1–14 for "how it
actually works underneath."

## Source of truth

Every doc in this folder references real file paths under `lib/`. If a doc
and the code ever disagree, trust the code and treat the doc as stale —
these files describe behavior as of the point they were written, not a
contract the code is required to match forever.
