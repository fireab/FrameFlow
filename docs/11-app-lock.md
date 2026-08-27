# App Lock (PIN)

An offline PIN gate over the app's UI, separate from onboarding and separate
from encryption. Not in the original SRS — added later, on request, to stop
someone who picks up an unlocked phone from opening FrameFlow straight to
the Timeline.

## The core design decision: the PIN is a pure UI gate

`AppLockService` (`lib/services/lock/app_lock_service.dart`) has **no
relationship whatsoever** to `CryptoService`'s AES key. It stores a salted
SHA-256 hash of the PIN in `SecureKeyStore` (`ff.applock.pin_hash_b64` /
`ff.applock.pin_salt_b64`) and does nothing else — it never touches, wraps,
or derives from the encryption key.

This is deliberate: if the PIN guarded actual data access, forgetting it
would be a second way to permanently lose your photos, on top of losing the
Recovery Code. Keeping it as a pure "is the UI allowed to render" check
means forgetting the PIN is always recoverable, and can never make data
unreadable.

```dart
Future<bool> hasPinSet() async => (await _keyStore.readPinHash()) != null;

Future<void> setPin(String pin) async {
  final salt = _generateSalt();               // 16 random bytes, Random.secure()
  final hash = await _hashPin(pin, salt);      // Sha256(salt + utf8(pin))
  await _keyStore.savePinSalt(salt);
  await _keyStore.savePinHash(hash);
}

Future<bool> verifyPin(String pin) async {
  final salt = await _keyStore.readPinSalt();
  final storedHash = await _keyStore.readPinHash();
  if (salt == null || storedHash == null) return false;
  return (await _hashPin(pin, salt)) == storedHash;
}
```

Whether App Lock is even *on* isn't a stored boolean anywhere — it's purely
derived from `hasPinSet()`. There's nothing that can drift out of sync with
reality, because there's only one fact (does a hash exist) instead of two
(a flag plus a hash).

## "Forgot PIN" — recovers in-app, no reinstall

The Recovery Code the user already saved during onboarding (see
[`09-onboarding.md`](09-onboarding.md)) is the base64 form of the same AES
key already sitting in this device's `SecureKeyStore`. Re-entering it
correctly is proof of identity with no network round-trip:

```dart
Future<bool> verifyRecoveryCodeForReset(String recoveryCode) async {
  final storedKeyB64 = await _keyStore.readAesKeyAsRecoveryCode();
  return storedKeyB64 != null && storedKeyB64.trim() == recoveryCode.trim();
}
```

`AppLockScreen` (`lib/features/lock/app_lock_screen.dart`) has three modes
(`_LockScreenMode`: `pin`, `forgotPinCode`, `forgotPinNewPin`):

1. **`pin`** — the default. Four-digit `PinEntryPad`
   (`lib/features/lock/pin_entry_pad.dart`); a wrong entry clears the input
   and shows "Wrong PIN — try again" without a fixed-height container (an
   earlier bug clipped that message — see the note in the widget itself).
   "Forgot PIN?" switches to `forgotPinCode`.
2. **`forgotPinCode`** — a text field for the Recovery Code.
   `AppNotifier.verifyRecoveryCodeForPinReset()` is checked here **first**,
   on its own, before the user is asked to pick a new PIN — so a wrong code
   fails fast instead of only after two rounds of PIN entry.
3. **`forgotPinNewPin`** — reuses `PinSetupForm` (the same widget onboarding
   and Settings use). On completion, `AppNotifier.resetPinWithRecoveryCode()`
   re-verifies the code (cheap, avoids trusting client-held state across the
   two steps) and calls `setPin()` again, unlocking immediately.

## Grace period, not instant lock

Locking on every single backgrounding would be annoying for something like
switching apps for ten seconds. Instead there's a configurable grace period
(1–15 minutes, default 2, `SettingsEntity.appLockGracePeriodMinutes`),
enforced by `AppNotifier.handleAppLifecycleChange()`
(`lib/state/app_notifier.dart`), wired to a `WidgetsBindingObserver` at the
app root (`FrameFlowApp` in `lib/app.dart`):

```dart
Future<void> handleAppLifecycleChange(AppLifecycleState lifecycleState) async {
  if (lifecycleState == AppLifecycleState.paused) {
    _backgroundedAt ??= DateTime.now();
    return;
  }
  if (lifecycleState != AppLifecycleState.resumed) return;

  final backgroundedAt = _backgroundedAt;
  _backgroundedAt = null;
  if (backgroundedAt == null) return;
  if (state.screen != AppScreen.main) return; // never lock over onboarding/splash/already-locked

  if (!await _appLockService.hasPinSet()) return;

  final elapsed = DateTime.now().difference(backgroundedAt);
  final settings = _settingsRepository.getOrCreate();
  if (elapsed >= Duration(minutes: settings.appLockGracePeriodMinutes)) {
    state = state.copyWith(screen: AppScreen.locked);
  }
}
```

Two details worth knowing:

- **Only `AppLifecycleState.paused` starts the clock, not `inactive`.**
  `inactive` also fires for brief, non-backgrounding interruptions — an
  incoming call overlay, pulling down the notification shade — that
  shouldn't count as "left the app." Starting the timer there would lock
  the app far too eagerly.
- **The guard `state.screen != AppScreen.main`** means resuming mid-onboarding,
  mid-splash, or while already on the lock screen never re-triggers a lock —
  only a normal, fully-in-the-app session can be interrupted this way.

## Where `AppScreen.locked` fits

`AppScreen` gained a fourth value: `bootstrapping, onboarding, main, locked`.
Two ways to land on it:

1. **Cold launch**, if a PIN is already set — `AppNotifier._bootstrap()`
   checks `hasPinSet()` right after loading settings and starts on `locked`
   instead of `main`.
2. **Resuming past the grace period**, as above.

`FrameFlowApp`'s root `switch` on `AppState.screen` renders `AppLockScreen`
for this case, same pattern as every other top-level screen.

## Setup paths

- **Onboarding** (`OnboardingStep.pinSetup`, last step before Timeline) —
  on by default, with a "Skip for now" link. See
  [`09-onboarding.md`](09-onboarding.md).
- **Settings → App Lock** (`AppLockSection`,
  `lib/features/settings/app_lock_section.dart`) — same accordion pattern as
  the gym/photo/lock rule sections. Turning it on or changing the PIN both
  push the same `PinSetupScreen`; turning it off calls `disableAppLock()`
  directly with no confirmation step (deliberately simpler than "Disconnect
  Telegram" — losing the PIN is low-stakes, it's not a data-loss action).
  The grace period is a `StepperRow`, clamped 1–15 minutes
  (`incAppLockGracePeriod` / `decAppLockGracePeriod`), persisted immediately
  through the normal `_persistSettings()` path.

Both setup paths funnel through the shared `PinSetupForm`
(`lib/features/lock/pin_setup_form.dart`): enter 4 digits, brief 150ms pause
so the last dot is visible, then confirm by entering the same 4 digits
again — a mismatch shows an error and resets both entries.

## What gets wiped, and when

- **"Disconnect Telegram"** (`AppNotifier.confirmDisconnect()`) wipes the PIN
  too — `SecureKeyStore.clearAll()` calls `clearPin()` internally, alongside
  the bot token/chat id/AES key. Disconnecting is already a full reset back
  to onboarding, so leaving a PIN behind with no way to reset it (no AES key
  left to verify a Recovery Code against) would just strand the user.
- **A restore never touches the PIN.** Restoring from a backup rebuilds
  settings/photos/workout logs/weight entries, but the PIN hash is
  deliberately absent from `BackupPayload` — see
  [`06-backup-restore.md`](06-backup-restore.md). A new device always needs
  its own fresh PIN.
