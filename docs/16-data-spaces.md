# Data spaces — the recovery code owns the data

Each recovery key (the AES key, shown once as the Recovery Code) has its
own ObjectBox database on the phone: `frameflow-spaces/<fingerprint>/`,
where the fingerprint is the first 8 bytes of the key's SHA-256, in hex
(`keyFingerprint`, `lib/services/storage/data_spaces.dart`). The folder
name never reveals the key.

| Folder | Holds |
|---|---|
| `frameflow-spaces/<fingerprint>/` | One setup's Flows, photos metadata, workouts, weight, settings |
| `frameflow-spaces/_pending/` | Used while no key exists (mid-onboarding, after a disconnect) |
| `frameflow-db/` | Pre-data-spaces database; moved into the current key's space on the first launch that has a key |

`ObjectBoxStore.open()` reads the key from `SecureKeyStore` and opens its
space (or `_pending`). The background sync isolate does the same, so it
only ever uploads the active setup's photos.

## What happens when

| User does | Result |
|---|---|
| Starts fresh — no code, same or new bot | New key → new empty space. Earlier data stays on the phone, untouched |
| Enters a code whose space is on this phone | That space reopens exactly as left (including photos not uploaded yet); Telegram isn't needed |
| Enters a code with no space here | The chat's pinned backup is decrypted and restored into a new space for that key |
| …and the phone still has the pre-data-spaces database whose `lastBackupMessageId` is that pinned message | That database is the same setup — it's moved into the key's space instead of restoring (keeps unsynced photos) |
| Enters a code matching neither | "This code doesn't match this phone's data or the latest backup in this chat." Nothing is written |
| Disconnects | Secrets cleared, reminders cancelled, space closed — nothing erased |

The restore prompt appears when the chat has a pinned backup **or** the
phone holds any earlier data (`DataSpaces.hasStoredData`).

## Switching spaces — `AppSession`

`lib/app/app_session.dart`. Every service holds the open database, so a
switch is a soft restart rather than a patch:

1. `reopenServices()` stops the sync trigger, closes the store, resets
   `get_it`, and re-runs `setupServiceLocator()` against the key now in
   secure storage.
2. `rebuildUi(carryOver:)` bumps a generation counter; `main.dart` keys its
   `ProviderScope` on it, so every provider is recreated against the new
   database. `carryOver` becomes the new `AppNotifier`'s first state (e.g.
   to stay on the recovery-code step); without it the notifier bootstraps
   normally.

Switches happen in `AppNotifier._startFreshWithNewKey()`,
`submitRestore()` and `confirmDisconnect()`.

## Telegram backups across setups

Each space stores its own `lastBackupMessageId`, so a backup only ever
unpins/deletes its own previous backup — a fresh setup can't delete an
earlier setup's backup.

Telegram only exposes a chat's **most recently pinned** message to bots.
With one bot per setup, every setup stays restorable from Telegram. With
two setups on the same bot, whichever backed up last owns the pin: the
other still reopens from this phone, but can't be restored from Telegram
on a new phone.

## Known edge

An install that started fresh *before* data spaces existed but never
finished (secrets for the new key saved, old data still in
`frameflow-db/`) will have that old data adopted by the new key on the
first launch after updating — the app can't tell the two apart. Its
Telegram backup is unaffected.
