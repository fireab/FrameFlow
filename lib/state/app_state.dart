enum AppScreen { bootstrapping, onboarding, main, locked }

enum OnboardingStep {
  welcome,
  connect,
  restorePrompt,
  recoveryCode,
  rhythm,
  pinSetup,
}

enum TokenStatus { idle, testing, success, error }

enum MainTab { timeline, camera, settings }

enum TimelineView { gallery, compare, slideshow }

enum CaptureState { idle, busy, done }

enum SettingsSection { none, appLock }

/// Root UI state — the direct analogue of the prototype's single flat
/// `state` object. Ephemeral view state (which tab, which photo indices,
/// toast text, capture progress) lives here; persisted domain data
/// (photos, settings) is instead exposed as separate stream-backed
/// providers that watch the repositories directly, per the plan's
/// "AppState.photos should not be a locally-mutated UI list" note —
/// schedule/profile fields are the one exception, kept here as an
/// editable working copy that's written through to `SettingsRepository`
/// on every change (see `AppNotifier`).
class AppState {
  final AppScreen screen;
  final OnboardingStep onboardingStep;

  final String token;
  final TokenStatus tokenStatus;
  final String? tokenErrorMessage;

  /// Chat id discovered by [TokenStatus.success]'s `discoverChatId` call —
  /// held here until onboarding decides whether to restore an existing
  /// pinned backup on that chat or generate a fresh Recovery Code.
  final int? discoveredChatId;
  final String? discoveredChannelName;

  /// Shown once during onboarding's Recovery Code step (base64 AES key).
  final String? recoveryCode;
  final bool recoveryCodeAcknowledged;

  final String profileName;
  final bool profileEditing;

  final int appLockGracePeriodMinutes;

  final MainTab tab;
  final TimelineView timelineView;
  final String? toast;

  final int compareBeforeIndex;
  final int compareAfterIndex;
  final double sliderPct;

  final int slideIndex;
  final bool autoplay;

  final CaptureState captureState;

  final SettingsSection settingsExpanded;
  final bool disconnectConfirming;

  /// Fresh-install restore path (SRS FR-7.4) — not present in the
  /// prototype, which always boots to onboarding.
  final bool hasPendingRestore;
  final String restoreRecoveryCodeInput;
  final String? restoreErrorMessage;
  final bool restoreInProgress;

  /// Whether a workout/weight write is waiting for its deferred backup
  /// flush (see `06-backup-restore.md`'s "Deferred flush for
  /// workout/weight") — kept in `AppState` rather than a private notifier
  /// field specifically so the Settings sync-status row can watch it and
  /// update reactively.
  final bool backupDirty;

  const AppState({
    this.screen = AppScreen.bootstrapping,
    this.onboardingStep = OnboardingStep.welcome,
    this.token = '',
    this.tokenStatus = TokenStatus.idle,
    this.tokenErrorMessage,
    this.discoveredChatId,
    this.discoveredChannelName,
    this.recoveryCode,
    this.recoveryCodeAcknowledged = false,
    this.profileName = '',
    this.profileEditing = false,
    this.appLockGracePeriodMinutes = 2,
    this.tab = MainTab.timeline,
    this.timelineView = TimelineView.gallery,
    this.toast,
    this.compareBeforeIndex = 0,
    this.compareAfterIndex = 0,
    this.sliderPct = 50,
    this.slideIndex = 0,
    this.autoplay = false,
    this.captureState = CaptureState.idle,
    this.settingsExpanded = SettingsSection.none,
    this.disconnectConfirming = false,
    this.hasPendingRestore = false,
    this.restoreRecoveryCodeInput = '',
    this.restoreErrorMessage,
    this.restoreInProgress = false,
    this.backupDirty = false,
  });

  AppState copyWith({
    AppScreen? screen,
    OnboardingStep? onboardingStep,
    String? token,
    TokenStatus? tokenStatus,
    Object? tokenErrorMessage = _sentinel,
    Object? discoveredChatId = _sentinel,
    Object? discoveredChannelName = _sentinel,
    Object? recoveryCode = _sentinel,
    bool? recoveryCodeAcknowledged,
    String? profileName,
    bool? profileEditing,
    int? appLockGracePeriodMinutes,
    MainTab? tab,
    TimelineView? timelineView,
    Object? toast = _sentinel,
    int? compareBeforeIndex,
    int? compareAfterIndex,
    double? sliderPct,
    int? slideIndex,
    bool? autoplay,
    CaptureState? captureState,
    SettingsSection? settingsExpanded,
    bool? disconnectConfirming,
    bool? hasPendingRestore,
    String? restoreRecoveryCodeInput,
    Object? restoreErrorMessage = _sentinel,
    bool? restoreInProgress,
    bool? backupDirty,
  }) {
    return AppState(
      screen: screen ?? this.screen,
      onboardingStep: onboardingStep ?? this.onboardingStep,
      token: token ?? this.token,
      tokenStatus: tokenStatus ?? this.tokenStatus,
      tokenErrorMessage: identical(tokenErrorMessage, _sentinel)
          ? this.tokenErrorMessage
          : tokenErrorMessage as String?,
      discoveredChatId: identical(discoveredChatId, _sentinel)
          ? this.discoveredChatId
          : discoveredChatId as int?,
      discoveredChannelName: identical(discoveredChannelName, _sentinel)
          ? this.discoveredChannelName
          : discoveredChannelName as String?,
      recoveryCode: identical(recoveryCode, _sentinel)
          ? this.recoveryCode
          : recoveryCode as String?,
      recoveryCodeAcknowledged:
          recoveryCodeAcknowledged ?? this.recoveryCodeAcknowledged,
      profileName: profileName ?? this.profileName,
      profileEditing: profileEditing ?? this.profileEditing,
      appLockGracePeriodMinutes:
          appLockGracePeriodMinutes ?? this.appLockGracePeriodMinutes,
      tab: tab ?? this.tab,
      timelineView: timelineView ?? this.timelineView,
      toast: identical(toast, _sentinel) ? this.toast : toast as String?,
      compareBeforeIndex: compareBeforeIndex ?? this.compareBeforeIndex,
      compareAfterIndex: compareAfterIndex ?? this.compareAfterIndex,
      sliderPct: sliderPct ?? this.sliderPct,
      slideIndex: slideIndex ?? this.slideIndex,
      autoplay: autoplay ?? this.autoplay,
      captureState: captureState ?? this.captureState,
      settingsExpanded: settingsExpanded ?? this.settingsExpanded,
      disconnectConfirming: disconnectConfirming ?? this.disconnectConfirming,
      hasPendingRestore: hasPendingRestore ?? this.hasPendingRestore,
      restoreRecoveryCodeInput:
          restoreRecoveryCodeInput ?? this.restoreRecoveryCodeInput,
      restoreErrorMessage: identical(restoreErrorMessage, _sentinel)
          ? this.restoreErrorMessage
          : restoreErrorMessage as String?,
      restoreInProgress: restoreInProgress ?? this.restoreInProgress,
      backupDirty: backupDirty ?? this.backupDirty,
    );
  }
}

const Object _sentinel = Object();
