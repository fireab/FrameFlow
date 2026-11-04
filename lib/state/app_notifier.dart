import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/service_locator.dart';
import '../core/errors/app_exceptions.dart';
import '../services/backup/backup_service.dart';
import '../services/capture/capture_flow_service.dart';
import '../services/crypto/crypto_service.dart';
import '../services/crypto/secure_key_store.dart';
import '../services/flows/flow_service.dart';
import '../services/flows/flow_status.dart';
import '../services/flows/reveal_dates.dart';
import '../services/flows/legacy_plan_migration.dart';
import '../services/lock/app_lock_service.dart';
import '../services/lock/unlock_rule_engine.dart';
import '../services/notifications/notification_service.dart';
import '../services/storage/entities/flow_entity.dart';
import '../services/storage/entities/photo_entity.dart';
import '../services/storage/entities/settings_entity.dart';
import '../services/storage/repositories/flow_repository.dart';
import '../services/storage/repositories/photo_repository.dart';
import '../services/storage/repositories/settings_repository.dart';
import '../services/storage/repositories/weight_entry_repository.dart';
import '../services/storage/repositories/workout_log_repository.dart';
import '../services/sync/connectivity_monitor.dart';
import '../services/sync/sync_queue.dart';
import '../services/telegram/telegram_api.dart';
import 'app_state.dart';
import 'flow_draft.dart';

enum ManualSyncResult { offline, synced }

/// The direct analogue of the prototype's `Component` class: one root
/// notifier owning every action method, mirroring its `setState`-with-
/// partial-patches shape via `state = state.copyWith(...)`. Real service
/// calls replace every one of the prototype's fake timers.
class AppNotifier extends Notifier<AppState> {
  Timer? _toastTimer;
  Timer? _autoplayTimer;

  SecureKeyStore get _keyStore => getIt<SecureKeyStore>();
  CryptoService get _crypto => getIt<CryptoService>();
  TelegramApi get _telegramApi => getIt<TelegramApi>();
  SettingsRepository get _settingsRepository => getIt<SettingsRepository>();
  PhotoRepository get _photoRepository => getIt<PhotoRepository>();
  WorkoutLogRepository get _workoutLogRepository =>
      getIt<WorkoutLogRepository>();
  WeightEntryRepository get _weightEntryRepository =>
      getIt<WeightEntryRepository>();
  SyncQueue get _syncQueue => getIt<SyncQueue>();
  ConnectivityMonitor get _connectivityMonitor => getIt<ConnectivityMonitor>();
  UnlockRuleEngine get _unlockRuleEngine => getIt<UnlockRuleEngine>();
  AppLockService get _appLockService => getIt<AppLockService>();
  NotificationService get _notificationService => getIt<NotificationService>();
  BackupService get _backupService => getIt<BackupService>();
  CaptureFlowService get _captureFlowService => getIt<CaptureFlowService>();
  LegacyPlanMigration get _legacyPlanMigration => getIt<LegacyPlanMigration>();
  FlowRepository get _flowRepository => getIt<FlowRepository>();
  FlowService get _flowService => getIt<FlowService>();

  @override
  AppState build() {
    ref.onDispose(() {
      _toastTimer?.cancel();
      _autoplayTimer?.cancel();
    });
    // Notifier.build() must be synchronous; kick the real async bootstrap
    // check off in a microtask rather than blocking construction.
    Future(_bootstrap);
    return const AppState();
  }

  Future<void> _bootstrap() async {
    final onboarded = await _keyStore.hasCompletedByotHandshake();
    if (!onboarded) {
      state = state.copyWith(
        screen: AppScreen.onboarding,
        onboardingStep: OnboardingStep.welcome,
      );
      return;
    }
    // Users who onboarded before Flows existed get their plan converted
    // into a first Flow; a no-op once every photo/check-in has a Flow.
    await _legacyPlanMigration.run();
    final settings = _settingsRepository.getOrCreate();
    _applySettingsToDraft(settings);
    // A cold launch is exactly as much "coming back to the app" as a
    // resume from background — if a PIN is set, it's required here too,
    // not just after backgrounding.
    final hasPinSet = await _appLockService.hasPinSet();
    state = state.copyWith(
      screen: hasPinSet ? AppScreen.locked : AppScreen.main,
    );
    // Self-heal any milestone photo whose threshold was already met but
    // never got persisted as unlocked (e.g. a restored backup taken
    // before the milestone was reached) — cheap no-op once a photo is
    // actually unlocked, since only still-locked rows are checked.
    await _unlockRuleEngine.reevaluateMilestones();
    // The single idempotent resync point (per NotificationService's own
    // doc comment) was previously only invoked after onboarding or a
    // settings edit — never on a plain app relaunch. Re-run it here too,
    // so a returning user's reminders are always re-established even if
    // something cleared them between sessions (e.g. a device reboot that
    // the OS boot receiver didn't catch, or a reinstall).
    await _rescheduleNotifications();
    _remindersRefreshedOn = DateTime.now();
    // A cross-session backstop for the deferred workout/weight backup
    // flush below: `_backupDirty` lives only in memory, so it can't
    // survive the process actually being killed mid-flush. Attempting a
    // backup on every cold launch closes that gap regardless — cheap,
    // since it only runs once per launch rather than per edit, and
    // `runBackupIfDue()` already no-ops silently if BYOT isn't connected.
    unawaited(_backupService.runBackupIfDue());
  }

  void _applySettingsToDraft(SettingsEntity s) {
    state = state.copyWith(
      profileName: s.profileName,
      gymWeekdays: s.gymWeekdays,
      gymTimeMinutesOfDay: s.gymTimeMinutesOfDay,
      photoWeekdays: s.photoWeekdays,
      photoTimeMinutesOfDay: s.photoTimeMinutesOfDay,
      maxPhotosPerDay: s.maxPhotosPerDay,
      lockRuleType: s.lockRuleType,
      lockRuleFixedDurationDays: s.lockRuleFixedDurationDays ?? 30,
      lockRuleFixedDayOfMonthPresetIndex:
          s.lockRuleFixedDayOfMonthPresetIndex ?? 0,
      lockRuleMilestoneThreshold: s.lockRuleMilestoneThreshold ?? 12,
      appLockGracePeriodMinutes: s.appLockGracePeriodMinutes,
    );
  }

  // ---- Onboarding: navigation -------------------------------------------

  void goWelcomeToConnect() =>
      state = state.copyWith(onboardingStep: OnboardingStep.connect);
  void goConnectBackToWelcome() =>
      state = state.copyWith(onboardingStep: OnboardingStep.welcome);
  void goRhythmBackToRecoveryCode() =>
      state = state.copyWith(onboardingStep: OnboardingStep.recoveryCode);
  void goRhythmToPinSetup() =>
      state = state.copyWith(onboardingStep: OnboardingStep.pinSetup);
  void goPinSetupBackToRhythm() =>
      state = state.copyWith(onboardingStep: OnboardingStep.rhythm);

  // ---- Onboarding: token / connection ------------------------------------

  void onTokenChange(String value) => state = state.copyWith(
    token: value,
    tokenStatus: TokenStatus.idle,
    tokenErrorMessage: null,
  );

  Future<void> testConnection() async {
    final token = state.token.trim();
    if (token.length < 10) {
      state = state.copyWith(
        tokenStatus: TokenStatus.error,
        tokenErrorMessage: 'Token looks too short — check and try again.',
      );
      return;
    }
    state = state.copyWith(tokenStatus: TokenStatus.testing);
    try {
      await _telegramApi.getMe(token);
      final chatId = await _telegramApi.discoverChatId(botToken: token);
      final chat = await _telegramApi.getChat(botToken: token, chatId: chatId);
      state = state.copyWith(
        tokenStatus: TokenStatus.success,
        discoveredChatId: chatId,
        discoveredChannelName: chat.title ?? chat.type,
      );
    } on TelegramAuthException {
      state = state.copyWith(
        tokenStatus: TokenStatus.error,
        tokenErrorMessage:
            'That token was rejected by Telegram — double-check it.',
      );
    } on TelegramSetupTimeoutException {
      state = state.copyWith(
        tokenStatus: TokenStatus.error,
        tokenErrorMessage:
            "Didn't see a message to the bot yet — send it anything and retry.",
      );
    } catch (e) {
      state = state.copyWith(
        tokenStatus: TokenStatus.error,
        tokenErrorMessage:
            'Could not reach Telegram — check your connection and retry.',
      );
    }
  }

  /// Checks the discovered chat for an existing pinned backup before
  /// deciding whether onboarding continues into the restore path or the
  /// normal fresh-key path.
  Future<void> continueFromToken() async {
    if (state.tokenStatus != TokenStatus.success) return;
    final chatId = state.discoveredChatId;
    if (chatId == null) return;

    try {
      final chat = await _telegramApi.getChat(
        botToken: state.token,
        chatId: chatId,
      );
      if (chat.pinnedMessage?.document != null) {
        state = state.copyWith(onboardingStep: OnboardingStep.restorePrompt);
        return;
      }
    } catch (_) {
      // If the pinned-backup check itself fails, fall through to normal
      // fresh-key onboarding rather than blocking setup entirely.
    }
    await _startFreshWithNewKey();
  }

  Future<void> _startFreshWithNewKey() async {
    final chatId = state.discoveredChatId;
    if (chatId == null) return;
    await _keyStore.saveBotToken(state.token);
    await _keyStore.saveChatId(chatId);
    final key = await _crypto.generateKey();
    await _keyStore.saveAesKey(key);
    state = state.copyWith(
      recoveryCode: base64Encode(key),
      recoveryCodeAcknowledged: false,
      onboardingStep: OnboardingStep.recoveryCode,
    );
  }

  // ---- Onboarding: restore path -------------------------------------------

  void onRestoreRecoveryCodeChange(String value) => state = state.copyWith(
    restoreRecoveryCodeInput: value,
    restoreErrorMessage: null,
  );

  Future<void> submitRestore() async {
    final chatId = state.discoveredChatId;
    if (chatId == null) return;
    state = state.copyWith(restoreInProgress: true, restoreErrorMessage: null);
    try {
      await _backupService.restoreFromPinnedBackup(
        botToken: state.token,
        chatId: chatId,
        recoveryCode: state.restoreRecoveryCodeInput,
      );
      // The restored backup can be stale relative to the restored workout
      // log history — e.g. a milestone was met after the last backup ran,
      // so the backed-up photo still shows as locked. The workout log
      // count just restored is authoritative, so re-run the milestone
      // check against it now rather than leaving that photo stuck locked
      // until the next unrelated workout check-in (SRS FR-7 — once
      // unlocked, a photo should never appear locked again).
      await _unlockRuleEngine.reevaluateMilestones();
      // Backups from before Flows existed carry no Flow — convert the
      // restored plan the same way an upgraded install is converted.
      await _legacyPlanMigration.run();
      final settings = _settingsRepository.getOrCreate();
      _applySettingsToDraft(settings);
      await _rescheduleNotifications();
      state = state.copyWith(screen: AppScreen.main, restoreInProgress: false);
    } on WrongRecoveryCodeException {
      state = state.copyWith(
        restoreInProgress: false,
        restoreErrorMessage: "That code didn't work — check it and try again.",
      );
    } catch (e) {
      state = state.copyWith(
        restoreInProgress: false,
        restoreErrorMessage:
            'Restore failed — check your connection and try again.',
      );
    }
  }

  Future<void> declineRestoreAndStartFresh() => _startFreshWithNewKey();

  // ---- Onboarding: recovery code -------------------------------------------

  void acknowledgeRecoveryCode() =>
      state = state.copyWith(recoveryCodeAcknowledged: true);

  void continueFromRecoveryCode() {
    if (!state.recoveryCodeAcknowledged) return;
    state = state.copyWith(onboardingStep: OnboardingStep.rhythm);
  }

  // ---- Onboarding: rhythm / shared schedule editors ------------------------

  void toggleGymDay(int index) {
    final updated = List<bool>.of(state.gymWeekdays);
    updated[index] = !updated[index];
    state = state.copyWith(gymWeekdays: updated);
    _persistSettings();
  }

  void setGymTimeMinutesOfDay(int minutes) {
    state = state.copyWith(gymTimeMinutesOfDay: minutes);
    _persistSettings();
  }

  static const int maxPhotoWeekdays = 3;

  /// Up to [maxPhotoWeekdays] days may be selected — returns false without
  /// changing anything if the caller tried to turn a 4th day on, so the UI
  /// can tell the user why the tap did nothing.
  bool togglePhotoWeekday(int index) {
    final updated = List<bool>.of(state.photoWeekdays);
    final turningOn = !updated[index];
    if (turningOn && updated.where((d) => d).length >= maxPhotoWeekdays) {
      return false;
    }
    updated[index] = !updated[index];
    state = state.copyWith(photoWeekdays: updated);
    _persistSettings();
    return true;
  }

  void setPhotoTimeMinutesOfDay(int minutes) {
    state = state.copyWith(photoTimeMinutesOfDay: minutes);
    _persistSettings();
  }

  void incMaxPhotosPerDay() {
    state = state.copyWith(
      maxPhotosPerDay: (state.maxPhotosPerDay + 1).clamp(1, 10),
    );
    _persistSettings();
  }

  void decMaxPhotosPerDay() {
    state = state.copyWith(
      maxPhotosPerDay: (state.maxPhotosPerDay - 1).clamp(1, 10),
    );
    _persistSettings();
  }

  void setLockRuleType(LockRuleType type) {
    state = state.copyWith(lockRuleType: type.snapshotValue);
    _persistSettings();
  }

  void incLockDays() {
    state = state.copyWith(
      lockRuleFixedDurationDays: (state.lockRuleFixedDurationDays + 1).clamp(
        1,
        90,
      ),
    );
    _persistSettings();
  }

  void decLockDays() {
    state = state.copyWith(
      lockRuleFixedDurationDays: (state.lockRuleFixedDurationDays - 1).clamp(
        1,
        90,
      ),
    );
    _persistSettings();
  }

  void incMilestone() {
    state = state.copyWith(
      lockRuleMilestoneThreshold: (state.lockRuleMilestoneThreshold + 1).clamp(
        1,
        50,
      ),
    );
    _persistSettings();
  }

  void decMilestone() {
    state = state.copyWith(
      lockRuleMilestoneThreshold: (state.lockRuleMilestoneThreshold - 1).clamp(
        1,
        50,
      ),
    );
    _persistSettings();
  }

  void setLockDatePresetIndex(int index) {
    state = state.copyWith(lockRuleFixedDayOfMonthPresetIndex: index);
    _persistSettings();
  }

  /// Resyncs every reminder/alert against the current Flow — see
  /// `NotificationService.rescheduleAllFromDb`.
  Future<void> _rescheduleNotifications() =>
      _notificationService.rescheduleAllFromDb(
        flow: _flowRepository.getCurrent(DateTime.now()),
        allPhotos: _photoRepository.getAll(),
      );

  Future<void> _persistSettings() async {
    final settings = _settingsRepository.getOrCreate();
    settings
      ..profileName = state.profileName
      ..gymWeekdaysMask = _maskFromList(state.gymWeekdays)
      ..gymTimeMinutesOfDay = state.gymTimeMinutesOfDay
      ..photoWeekdaysMask = _maskFromList(state.photoWeekdays)
      ..photoTimeMinutesOfDay = state.photoTimeMinutesOfDay
      ..maxPhotosPerDay = state.maxPhotosPerDay
      ..lockRuleType = state.lockRuleType
      ..lockRuleFixedDurationDays = state.lockRuleFixedDurationDays
      ..lockRuleFixedDayOfMonthPresetIndex =
          state.lockRuleFixedDayOfMonthPresetIndex
      ..lockRuleMilestoneThreshold = state.lockRuleMilestoneThreshold
      ..appLockGracePeriodMinutes = state.appLockGracePeriodMinutes;
    await _settingsRepository.save(settings);
    // Every settings edit (schedule, lock rule, app-lock grace period) is
    // backed-up data too — without this, editing your gym schedule and
    // nothing else wouldn't show up as "pending" anywhere, and wouldn't
    // reach the pinned backup until the next unrelated photo/workout
    // trigger happened to fire. Same deferred-flush mechanism as
    // workout/weight (see `06-backup-restore.md`).
    _markBackupDirty();
    // Re-registering OS alarms on every single tap is comparatively
    // expensive — debounce just this side effect, not the persistence
    // above, which must stay immediate for correctness.
    unawaited(_debouncedReschedule());
  }

  Timer? _rescheduleDebounce;
  Future<void> _debouncedReschedule() async {
    _rescheduleDebounce?.cancel();
    final completer = Completer<void>();
    _rescheduleDebounce = Timer(const Duration(milliseconds: 600), () async {
      await _rescheduleNotifications();
      completer.complete();
    });
    return completer.future;
  }

  int _maskFromList(List<bool> days) {
    var mask = 0;
    for (var i = 0; i < days.length; i++) {
      if (days[i]) mask |= (1 << i);
    }
    return mask;
  }

  Future<void> finishOnboarding() async {
    final settings = _settingsRepository.getOrCreate();
    settings
      ..profileName = state.profileName.isEmpty ? 'Alex' : state.profileName
      ..isOnboarded = true
      ..trackingStartedAt = DateTime.now();
    await _settingsRepository.save(settings);
    // The first Flow was created in the onboarding wizard; this only ties
    // any stray untagged rows to it.
    await _legacyPlanMigration.run();
    await _rescheduleNotifications();
    state = state.copyWith(screen: AppScreen.main, tab: MainTab.timeline);
  }

  // ---- Flows -------------------------------------------------------------------

  /// Saves a Flow from the create-a-Flow wizard. Only one Flow can be
  /// Active or Upcoming at a time — the UI only offers "Start a new Flow"
  /// when there is none, so this refuses rather than guessing which wins.
  ///
  /// [replaceCurrent] is for onboarding only: going back from the PIN step
  /// and through the wizard again replaces the Flow created moments
  /// earlier, which can't have any photos yet.
  Future<void> createFlow(
    FlowDraft draft, {
    bool replaceCurrent = false,
  }) async {
    final current = _flowRepository.getCurrent(DateTime.now());
    if (current != null) {
      if (!replaceCurrent ||
          _photoRepository.getByFlow(current.id).isNotEmpty) {
        throw StateError('Another Flow is still active or upcoming.');
      }
      _flowRepository.remove(current.id);
    }
    await _flowRepository.insert(draft.toEntity());
    await _afterFlowChange();
  }

  /// Gives a Flow converted from the pre-Flows plan its end date and
  /// reveal dates. From then on its new photos unlock on reveal dates,
  /// and no older photo of it stays locked past its completion.
  Future<void> finishConvertedFlowSetup(
    FlowEntity flow,
    DateTime end,
    List<DateTime> reveals,
  ) async {
    flow
      ..endDate = dateOnly(end)
      ..revealDayKeys = reveals.map(dayKey).toList();
    await _flowRepository.update(flow);
    await _flowService.capUnlocksAtCompletion(flow);
    await _afterFlowChange();
  }

  /// Stops [flow] early — a reason is required (the service enforces it).
  /// Its still-locked photos unlock, and their pending alerts are dropped.
  Future<void> stopFlow(FlowEntity flow, String reason) async {
    final unlockedAlertIds = await _flowService.stopFlow(flow, reason);
    for (final id in unlockedAlertIds) {
      await _notificationService.cancelUnlockAlert(id);
    }
    await _afterFlowChange();
  }

  Future<void> archiveFlow(FlowEntity flow) async {
    await _flowService.archive(flow);
    _markBackupDirty();
  }

  Future<void> unarchiveFlow(FlowEntity flow) async {
    await _flowService.unarchive(flow);
    _markBackupDirty();
  }

  /// Saves edits made on the Flow details screen.
  Future<void> updateFlow(FlowEntity flow) async {
    await _flowRepository.update(flow);
    await _flowService.capUnlocksAtCompletion(flow);
    await _afterFlowChange();
  }

  Future<void> _afterFlowChange() async {
    _markBackupDirty();
    await _rescheduleNotifications();
  }

  // ---- Onboarding: PIN setup -------------------------------------------

  Future<void> finishOnboardingWithPin(String pin) async {
    await _appLockService.setPin(pin);
    await finishOnboarding();
  }

  Future<void> skipPinSetupAndFinishOnboarding() => finishOnboarding();

  // ---- Main shell ----------------------------------------------------------

  void setTab(MainTab tab) => state = state.copyWith(tab: tab);
  void setTimelineView(TimelineView view) =>
      state = state.copyWith(timelineView: view);

  // ---- Timeline: gallery -----------------------------------------------------

  void photoTapLocked(PhotoEntity photo) {
    final unlockDate = photo.unlockDate;
    final days = unlockDate == null
        ? null
        : unlockDate.difference(DateTime.now()).inDays + 1;
    final text = days == null
        ? 'Unlocks after enough workouts are logged'
        : 'Unlocks in $days day${days == 1 ? '' : 's'}';
    state = state.copyWith(toast: text);
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 2), () {
      state = state.copyWith(toast: null);
    });
  }

  // ---- Timeline: compare -----------------------------------------------------

  /// Picked directly from the day-selector sheet, which only ever offers
  /// days on/before the current "after" day — this clamp is a defense-in-
  /// depth backstop, not the primary enforcement of that invariant.
  void setCompareBeforeIndex(int index) {
    state = state.copyWith(
      compareBeforeIndex: index > state.compareAfterIndex
          ? state.compareAfterIndex
          : index,
    );
  }

  /// Mirror of [setCompareBeforeIndex] — the sheet only offers days
  /// on/after the current "before" day.
  void setCompareAfterIndex(int index) {
    state = state.copyWith(
      compareAfterIndex: index < state.compareBeforeIndex
          ? state.compareBeforeIndex
          : index,
    );
  }

  void onSliderChange(double pct) => state = state.copyWith(sliderPct: pct);

  // ---- Timeline: slideshow ----------------------------------------------------

  void prevSlide(int unlockedCount) {
    if (unlockedCount == 0) return;
    state = state.copyWith(
      slideIndex: (state.slideIndex - 1 + unlockedCount) % unlockedCount,
    );
  }

  void nextSlide(int unlockedCount) {
    if (unlockedCount == 0) return;
    state = state.copyWith(slideIndex: (state.slideIndex + 1) % unlockedCount);
  }

  void jumpToSlide(int index) => state = state.copyWith(slideIndex: index);

  void toggleAutoplay(int unlockedCount) {
    final next = !state.autoplay;
    state = state.copyWith(autoplay: next);
    _autoplayTimer?.cancel();
    if (next) {
      _autoplayTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
        nextSlide(unlockedCount);
      });
    }
  }

  // ---- Workout check-in --------------------------------------------------------

  /// One check-in per calendar day (enforced in `WorkoutLogRepository` — a
  /// `null` entry means today was already logged, so there's nothing new
  /// to evaluate or back up). A check-in counts toward the Active Flow, so
  /// with none running there's nothing to log it against. Returns whether
  /// a check-in was recorded.
  Future<bool> logWorkout() async {
    final flow = _flowRepository.getCurrent(DateTime.now());
    if (flow == null ||
        flowStatusOn(flow, DateTime.now()) != FlowStatus.active) {
      return false;
    }
    final entry = await _workoutLogRepository.logWorkout(flowId: flow.id);
    if (entry == null) return false;
    // Only photos from before Flows existed can still be milestone-locked.
    await _unlockRuleEngine.reevaluateMilestones();
    _markBackupDirty();
    return true;
  }

  /// Reverses a wrong tap — only works within `workoutUndoWindow` of
  /// logging (enforced in the repository). Doesn't need to touch
  /// `UnlockRuleEngine`: unlocks are one-way forever (see
  /// `07-unlock-rules.md`), so even if this undoes the check-in that had
  /// just unlocked a milestone photo, that photo stays unlocked.
  Future<bool> undoWorkout() async {
    final ok = await _workoutLogRepository.undoTodaysEntry();
    if (ok) _markBackupDirty();
    return ok;
  }

  // ---- Weight tracker ------------------------------------------------------------

  /// Logs a new reading and, since [unit] is what the user just chose in
  /// the add-entry sheet, also makes it the going-forward display/entry
  /// unit — no separate settings toggle needed for something this minor.
  Future<void> logWeight(double value, String unit) async {
    await _weightEntryRepository.addEntry(value: value, unit: unit);
    await setWeightUnit(unit);
    _markBackupDirty();
  }

  Future<void> deleteWeightEntry(int id) async {
    await _weightEntryRepository.deleteEntry(id);
    _markBackupDirty();
  }

  Future<void> setWeightUnit(String unit) async {
    final settings = _settingsRepository.getOrCreate();
    if (settings.weightUnit == unit) return;
    settings.weightUnit = unit;
    await _settingsRepository.save(settings);
  }

  /// Saved straight to the settings row rather than through
  /// [_persistSettings] — the camera timer isn't backed up, so changing it
  /// must not mark the backup dirty or reschedule reminders.
  Future<void> setCameraTimerSeconds(int seconds) async {
    final settings = _settingsRepository.getOrCreate();
    if (settings.cameraTimerSeconds == seconds) return;
    settings.cameraTimerSeconds = seconds;
    await _settingsRepository.save(settings);
  }

  // ---- Deferred backup flush --------------------------------------------------------

  /// Workout/weight writes above mark `state.backupDirty` instead of
  /// backing up immediately — the actual push happens at a real boundary
  /// (leaving the weight screen, or the app being backgrounded; see
  /// [handleAppLifecycleChange]) so a burst of edits collapses into one
  /// upload instead of firing one per tap. `BackupService.runBackupIfDue`
  /// itself serializes overlapping calls, so this never races against the
  /// photo-sync/milestone-unlock triggers that back up immediately on
  /// their own. Kept in `AppState` (not a private field) specifically so
  /// the Settings sync-status row can watch it and update reactively.
  void _markBackupDirty() {
    if (!state.backupDirty) state = state.copyWith(backupDirty: true);
  }

  void flushBackupIfDirty() {
    if (!state.backupDirty) return;
    state = state.copyWith(backupDirty: false);
    unawaited(_backupService.runBackupIfDue());
  }

  // ---- Settings: manual sync ----------------------------------------------------------

  /// The Settings screen's sync-status row — an explicit "try now" for a
  /// user who doesn't want to wait for the next automatic trigger. Checks
  /// connectivity first rather than letting a doomed-to-fail upload
  /// attempt quietly mark photos as failed/backed-off; a manual tap while
  /// offline should say so, not look like a failed sync.
  Future<ManualSyncResult> syncNow() async {
    if (!await _connectivityMonitor.isOnlineNow()) {
      return ManualSyncResult.offline;
    }
    await _syncQueue.processPendingUploads();
    await _backupService.runBackupIfDue();
    if (state.backupDirty) state = state.copyWith(backupDirty: false);
    return ManualSyncResult.synced;
  }

  // ---- Camera ------------------------------------------------------------------

  Future<void> takePhoto(Uint8List rawBytes) async {
    if (state.captureState != CaptureState.idle) return;
    state = state.copyWith(captureState: CaptureState.busy);
    try {
      await _captureFlowService.captureAndQueue(rawBytes);
      state = state.copyWith(captureState: CaptureState.done);
    } on DailyPhotoLimitReachedException catch (e) {
      state = state.copyWith(captureState: CaptureState.idle, toast: e.message);
      _toastTimer?.cancel();
      _toastTimer = Timer(
        const Duration(seconds: 2),
        () => state = state.copyWith(toast: null),
      );
    } on NoActiveFlowException catch (e) {
      state = state.copyWith(captureState: CaptureState.idle, toast: e.message);
      _toastTimer?.cancel();
      _toastTimer = Timer(
        const Duration(seconds: 2),
        () => state = state.copyWith(toast: null),
      );
    } catch (e) {
      // Surface capture failures as a toast rather than leaving the UI
      // stuck on the busy overlay indefinitely.
      state = state.copyWith(
        captureState: CaptureState.idle,
        toast: 'Could not save that photo — try again.',
      );
      _toastTimer?.cancel();
      _toastTimer = Timer(
        const Duration(seconds: 2),
        () => state = state.copyWith(toast: null),
      );
    }
  }

  void backToTimeline() => state = state.copyWith(
    captureState: CaptureState.idle,
    tab: MainTab.timeline,
    timelineView: TimelineView.gallery,
  );

  // ---- Settings: profile --------------------------------------------------------

  void startEditName() => state = state.copyWith(profileEditing: true);

  void onProfileNameChange(String value) =>
      state = state.copyWith(profileName: value);

  void stopEditName() {
    state = state.copyWith(profileEditing: false);
    _persistSettings();
  }

  // ---- Settings: accordion --------------------------------------------------------

  void toggleGymExpand() => state = state.copyWith(
    settingsExpanded: state.settingsExpanded == SettingsSection.gym
        ? SettingsSection.none
        : SettingsSection.gym,
  );
  void togglePhotoExpand() => state = state.copyWith(
    settingsExpanded: state.settingsExpanded == SettingsSection.photo
        ? SettingsSection.none
        : SettingsSection.photo,
  );
  void toggleLockExpand() => state = state.copyWith(
    settingsExpanded: state.settingsExpanded == SettingsSection.lock
        ? SettingsSection.none
        : SettingsSection.lock,
  );
  void toggleAppLockExpand() => state = state.copyWith(
    settingsExpanded: state.settingsExpanded == SettingsSection.appLock
        ? SettingsSection.none
        : SettingsSection.appLock,
  );

  // ---- Settings: disconnect --------------------------------------------------------

  void requestDisconnect() =>
      state = state.copyWith(disconnectConfirming: true);
  void cancelDisconnect() =>
      state = state.copyWith(disconnectConfirming: false);

  Future<void> confirmDisconnect() async {
    await _keyStore.clearAll();
    state = const AppState(
      screen: AppScreen.onboarding,
      onboardingStep: OnboardingStep.welcome,
    );
  }

  // ---- App lock: settings --------------------------------------------------------

  Future<bool> hasPinSet() => _appLockService.hasPinSet();

  /// Used by the Settings section for both "turn on" (no PIN yet) and
  /// "change PIN" (one already set) — both just set a new one, since the
  /// user is already inside an authenticated app session either way.
  Future<void> setAppLockPin(String pin) => _appLockService.setPin(pin);

  Future<void> disableAppLock() => _appLockService.clearPin();

  void incAppLockGracePeriod() {
    state = state.copyWith(
      appLockGracePeriodMinutes: (state.appLockGracePeriodMinutes + 1).clamp(
        1,
        15,
      ),
    );
    _persistSettings();
  }

  void decAppLockGracePeriod() {
    state = state.copyWith(
      appLockGracePeriodMinutes: (state.appLockGracePeriodMinutes - 1).clamp(
        1,
        15,
      ),
    );
    _persistSettings();
  }

  // ---- App lock: the lock screen itself --------------------------------------------------------

  Future<bool> unlockApp(String pin) async {
    final ok = await _appLockService.verifyPin(pin);
    if (ok) state = state.copyWith(screen: AppScreen.main);
    return ok;
  }

  /// Checked on its own first, before the lock screen even shows the
  /// "set a new PIN" step — so a wrong code fails fast instead of only
  /// after the user has gone through re-entering a new PIN twice.
  /// [resetPinWithRecoveryCode] re-checks it again when actually applying
  /// the reset, which is cheap and avoids trusting client-held state
  /// across the two steps.
  Future<bool> verifyRecoveryCodeForPinReset(String recoveryCode) =>
      _appLockService.verifyRecoveryCodeForReset(recoveryCode);

  /// "Forgot PIN" recovery — verifying the Recovery Code is enough proof
  /// of ownership to set a brand new PIN and unlock immediately, with no
  /// network round-trip and no re-onboarding. See `AppLockService`'s doc
  /// comment for why this is safe.
  Future<bool> resetPinWithRecoveryCode(
    String recoveryCode,
    String newPin,
  ) async {
    final ok = await _appLockService.verifyRecoveryCodeForReset(recoveryCode);
    if (!ok) return false;
    await _appLockService.setPin(newPin);
    state = state.copyWith(screen: AppScreen.main);
    return true;
  }

  // ---- App lock: background/resume timing --------------------------------------------------------

  DateTime? _backgroundedAt;

  /// Wired to a `WidgetsBindingObserver` at the app root (see
  /// `FrameFlowApp`). Only [AppLifecycleState.paused] starts the clock —
  /// `inactive` also fires for brief, non-backgrounding interruptions
  /// (an incoming call overlay, pulling down the notification shade) that
  /// shouldn't count toward the grace period.
  DateTime? _remindersRefreshedOn;

  /// Flow reminders are scheduled only a couple of weeks ahead (see
  /// `NotificationService.rescheduleAllFromDb`), so top them up on the
  /// first resume of each day — which is also what drops them once the
  /// Flow has ended.
  void _refreshRemindersIfNewDay() {
    if (state.screen != AppScreen.main && state.screen != AppScreen.locked) {
      return; // not onboarded yet
    }
    final today = DateTime.now();
    final last = _remindersRefreshedOn;
    if (last != null &&
        last.year == today.year &&
        last.month == today.month &&
        last.day == today.day) {
      return;
    }
    _remindersRefreshedOn = today;
    unawaited(_rescheduleNotifications());
  }

  Future<void> handleAppLifecycleChange(
    AppLifecycleState lifecycleState,
  ) async {
    if (lifecycleState == AppLifecycleState.paused) {
      _backgroundedAt ??= DateTime.now();
      flushBackupIfDirty();
      return;
    }
    if (lifecycleState != AppLifecycleState.resumed) return;
    _refreshRemindersIfNewDay();

    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (backgroundedAt == null) return;
    if (state.screen != AppScreen.main) {
      return; // never lock over onboarding/splash/already-locked
    }

    final hasPinSet = await _appLockService.hasPinSet();
    if (!hasPinSet) return;

    final elapsed = DateTime.now().difference(backgroundedAt);
    final settings = _settingsRepository.getOrCreate();
    if (elapsed >= Duration(minutes: settings.appLockGracePeriodMinutes)) {
      state = state.copyWith(screen: AppScreen.locked);
    }
  }
}
