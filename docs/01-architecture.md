# Architecture

## Two layers, composed at startup

**`lib/services/`** — plain Dart, framework-agnostic. Owns everything that
isn't UI: Telegram API access, AES-256-GCM encryption, ObjectBox persistence,
camera capture + compression, the background sync queue, local notifications,
and backup/recovery. Wired together with **`get_it`** (`lib/app/service_locator.dart`)
so this layer has no dependency on Riverpod or any particular UI
state-management choice — it could be dropped behind a completely different
UI without changes.

**UI layer** (`lib/features/`, `lib/state/`) — **Riverpod**. One root
`AppNotifier` (`lib/state/app_notifier.dart`) owns a single flat `AppState`
object (`lib/state/app_state.dart`) and exposes action methods that mutate
it; screens read derived values via `Provider`s in `lib/state/providers.dart`.
This mirrors the original Claude Design prototype's shape almost exactly —
one state object, action methods that patch it, pure `renderVals()`-style
computed functions — which is why Riverpod was chosen over `flutter_bloc` or
plain `StatefulWidget`.

## Dependency injection: `get_it`

`lib/app/service_locator.dart`'s `setupServiceLocator()` runs once at
startup (`lib/app/bootstrap.dart`) and registers every service as a lazy
singleton. Construction order matters for a few callback wirings:

- `UnlockRuleEngine.onMilestoneUnlocked` is set after `UnlockRuleEngine`
  itself is registered, and calls `getIt<NotificationService>()` and
  `getIt<BackupService>()` lazily *inside* the callback (not at registration
  time) — so it doesn't matter that those two are registered later in the
  same function.
- `SyncQueue.onBatchHadSuccess` does the same thing for `BackupService`.
- `CaptureFlowService.enqueueForSync` is a plain closure over
  `SyncQueue.enqueue`, keeping `CaptureFlowService` decoupled from the sync
  layer's existence (useful for testing capture in isolation).

The UI layer reaches services either directly via `getIt<T>()` (e.g.
`AppNotifier` does this for every service it needs) or through Riverpod
`StreamProvider`s that wrap a repository's `.watch()` stream
(`lib/state/providers.dart`).

## State management: one `AppState`, one `AppNotifier`

`AppState` (`lib/state/app_state.dart`) holds:

- **Ephemeral UI state**: which screen/tab/onboarding-step is active, toast
  text, capture-in-progress state, slideshow autoplay, compare-slider
  position, form-editing flags.
- **An editable working copy of settings** (schedule days/times, lock rule):
  kept here so schedule editors can mutate it optimistically, but every
  mutation writes through to `SettingsRepository` immediately
  (`AppNotifier._persistSettings()`), so this is never a divergent source of
  truth — it's a UI-friendly mirror.

**Persisted domain data (photos, workout logs, weight entries, settings) is
deliberately *not* kept as a locally-mutated list in `AppState`.** Instead it's exposed as
`StreamProvider`s in `providers.dart` that watch the ObjectBox repositories
directly:

```dart
final photosProvider = StreamProvider<List<PhotoEntity>>(...);
final settingsProvider = StreamProvider<SettingsEntity>(...);
final workoutLogsProvider = StreamProvider<List<WorkoutLogEntity>>(...);
final workoutCountProvider = StreamProvider<int>(...);
final weightEntriesProvider = StreamProvider<List<WeightEntryEntity>>(...);
```

Screens `ref.watch()` these directly rather than going through `AppState`,
so a database write from anywhere (capture, sync, restore, a background
isolate) is reflected in the UI automatically without `AppNotifier` having to
manually refresh anything.

## Folder structure

```
lib/
  main.dart                    // ProviderScope + bootstrap()
  app.dart                     // MaterialApp, theme, root screen switch

  app/
    bootstrap.dart              // ObjectBox, workmanager, get_it, timezone init — before runApp
    service_locator.dart        // get_it registrations
    app_lifecycle_sync_trigger.dart  // WidgetsBindingObserver: sync + catch-up on resume

  core/
    constants.dart              // Telegram limits, backoff constants, notification id bands
    errors/app_exceptions.dart
    theme/                      // colors, text styles, spacing tokens
    widgets/                    // dumb reusable widgets (buttons, chips, steppers)
    utils/                      // pure functions (schedule summaries, unlock-date-text, capture availability)

  state/
    app_state.dart              // the flat state object + every enum
    app_notifier.dart           // every action method
    providers.dart              // appNotifierProvider + repository-backed StreamProviders

  features/                     // one folder per screen area — see feature docs for detail
    onboarding/  main/  timeline/  camera/  settings/  flows/  lock/  weight/

  services/                     // framework-agnostic — see the numbered docs for each subsystem
    telegram/  crypto/  storage/  camera/  capture/  sync/  notifications/  backup/  lock/  export/  flows/
```

## Design tokens

Colors, spacing, and type live in `lib/core/theme/`. The two non-obvious
ones are conversions from the original prototype's `oklch()` CSS colors to
exact sRGB hex (not eyeballed): `background` (`#E6DCD4`, warm off-white) and
`bulletTextMuted` (`#51453E`, onboarding welcome bullets only) — both
documented inline in `app_colors.dart` with the source `oklch()` value.
