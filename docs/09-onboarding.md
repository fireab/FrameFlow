# Onboarding

`OnboardingFlow` (`lib/features/onboarding/onboarding_flow.dart`) switches
on `AppState.onboardingStep` (`OnboardingStep` enum:
`welcome, connect, restorePrompt, recoveryCode, rhythm, pinSetup`). Routing
between steps is entirely driven by `AppNotifier` action methods — no step
decides its own next step.

## 1. Welcome (`OnboardingWelcomeStep`)

Static content: the app logo (`assets/branding/logo_mark.png`), the
FrameFlow name and tagline, a short explanation of what the app does and
why the time-lock matters, and three icon bullets (encryption, Telegram
storage, schedule-driven unlock). "Get started" → `goWelcomeToConnect()` →
`OnboardingStep.connect`.

## 2. Connect (`OnboardingConnectStep`)

The BYOT handshake. A collapsible "Don't have a bot token yet?" panel
(`_BotSetupGuide`, local widget state, not persisted) shows 5 numbered steps
for creating a bot via Telegram's BotFather and getting its token — including
the "message your bot first" step, which is required because Telegram bots
literally cannot message a user who has never messaged them first (this is
how `discoverChatId` finds a chat id to use at all).

- Token field → `onTokenChange()` updates `state.token`, resets
  `tokenStatus` to `idle`.
- "Test connection" → `testConnection()`: `TelegramApi.getMe(token)` (is
  this a valid bot token at all?) → `discoverChatId()` (long-polls
  `getUpdates` for up to 5 minutes waiting for a message *to* the bot) →
  `getChat()` (fetch the chat's display name for the "Connected — found
  'X'" confirmation). Any failure along this chain sets `tokenStatus =
  error` with a specific message.
- "Continue" (enabled only once `tokenStatus == success`) →
  `continueFromToken()`, which checks whether the discovered chat already
  has a pinned backup document:
  - **Yes** → `OnboardingStep.restorePrompt`
  - **No** → `_startFreshWithNewKey()` → generates a new AES key,
    `OnboardingStep.recoveryCode`

## 2b. Restore prompt (`OnboardingRestoreStep`) — only if a backup exists

Shown only when the discovered Telegram chat already has a pinned backup
(meaning: this bot was connected to FrameFlow before, on this device or a
different one). Two paths:

- Paste the old Recovery Code → `submitRestore()` → see
  [`06-backup-restore.md`](06-backup-restore.md) for the full restore
  sequence. On success, jumps straight past the rest of onboarding to
  `AppScreen.main`.
- "I don't have it — start fresh" → `declineRestoreAndStartFresh()` →
  `_startFreshWithNewKey()`, same as the no-backup-found path above. The old
  backup's photos become permanently undecryptable once this path is taken
  (a new, different key is generated).

## 3. Recovery code (`OnboardingRecoveryCodeStep`)

Shows the just-generated AES key as a base64 string, once. This is the only
copy the user will ever see outside their own secure storage — the app
never displays it again after this screen.

- A "WHERE TO STORE IT" card with concrete recommendations (password
  manager, written backup) and an explicit anti-pattern warning (don't leave
  it as a screenshot on the same phone — if the phone is lost, the code
  goes with it).
- A "HOW IT GETS USED" explainer: the code is only ever needed again if
  reinstalling/switching phones, entered exactly once during the restore
  prompt, case-sensitive, and a wrong code just fails to decrypt rather than
  silently restoring the wrong thing.
- A required checkbox ("I've saved this somewhere safe") gates the
  "Continue" button — `acknowledgeRecoveryCode()` /
  `continueFromRecoveryCode()`. This is a deliberate friction point: closes
  the SRS FR-7 gap where the AES key would otherwise exist nowhere except a
  Keystore entry that a reinstall wipes.

## 4. Create your first Flow (`OnboardingRhythmStep`)

Hosts the create-a-Flow wizard (`FlowWizard.newFlow`,
`lib/features/flows/flow_wizard.dart`): name / purpose / expected result →
start & end date → reveal dates → gym & photo rhythm. Finishing calls
`AppNotifier.createFlow(draft, replaceCurrent: true)` and then
`goRhythmToPinSetup()` → `OnboardingStep.pinSetup`. `replaceCurrent` lets a
user who goes back from the PIN step re-run the wizard: the Flow created
moments earlier (which can't have photos yet) is replaced rather than
refused. See [`15-flows.md`](15-flows.md).

The enum value is still `OnboardingStep.rhythm` for history's sake; the
step used to show the global gym/photo/lock-rule editors, which no longer
exist.

## 5. Lock the app (`OnboardingPinSetupStep`)

The last step. Wraps the same `PinSetupForm` used by the lock screen's
forgot-PIN reset and Settings' App Lock section (see
[`11-app-lock.md`](11-app-lock.md)) — enter a 4-digit PIN, confirm it once
more. On by default, but skippable:

- Complete the form → `finishOnboardingWithPin(pin)` → sets the PIN
  (`AppLockService.setPin()`) then calls `finishOnboarding()`.
- "Skip for now" → `skipPinSetupAndFinishOnboarding()` → calls
  `finishOnboarding()` directly, no PIN set. App Lock can always be turned
  on later from Settings.

Either path ends at the same `finishOnboarding()`:

```dart
Future<void> finishOnboarding() async {
  final settings = _settingsRepository.getOrCreate();
  settings
    ..profileName = state.profileName.isEmpty ? 'Alex' : state.profileName
    ..isOnboarded = true
    ..trackingStartedAt = DateTime.now();
  await _settingsRepository.save(settings);
  await _notificationService.rescheduleAllFromDb(settings: settings, allPhotos: const []);
  state = state.copyWith(screen: AppScreen.main, tab: MainTab.timeline);
}
```

`trackingStartedAt` set here is what the Activity calendar (Timeline → tap
the stats card) uses to avoid showing "missed" for dates before the app was
even in use — see the calendar's own inline docs
(`lib/features/timeline/activity_calendar_data.dart`) for the fallback logic
that also covers accounts that onboarded before this field existed.

Note that `AppScreen` only flips to `main` here — if a PIN was just set,
nothing forces an immediate lock screen; the user is already mid-session and
the grace-period/resume logic in [`11-app-lock.md`](11-app-lock.md) only
kicks in from the *next* time the app is backgrounded.

## Disconnect — the reverse of onboarding

`AppNotifier.confirmDisconnect()` (Settings → "Disconnect Telegram" →
confirm) wipes the BYOT secrets **and the App Lock PIN** from
`SecureKeyStore` (`clearAll()` calls `clearPin()` internally) and resets
`AppState` back to `OnboardingStep.welcome`. The PIN is included here
because disconnecting already throws away the AES key — without it there'd
be no way to verify a Recovery Code for a "forgot PIN" reset, so a leftover
PIN would just strand the next person to open the app. It does **not** touch
ObjectBox — photo metadata, workout logs, weight entries, and settings all
survive a disconnect. Re-onboarding with the same bot afterward will hit the
restore-prompt path described above, since the pinned backup is still there
— and will ask for a fresh PIN again during the rhythm/pin-setup steps.
