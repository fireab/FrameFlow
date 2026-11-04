import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/flows/flow_status.dart';
import '../services/notifications/notification_service.dart';
import '../services/storage/repositories/flow_repository.dart';
import '../services/storage/repositories/settings_repository.dart';
import '../services/sync/connectivity_monitor.dart';
import '../services/sync/sync_queue.dart';

/// Two of the three sync triggers described in the plan (the third is the
/// `workmanager` periodic task, which runs independently of the app's UI
/// lifecycle): sync immediately when connectivity comes back while the
/// app is foregrounded, and sync again whenever the app is resumed — a
/// safety net that keeps the queue draining promptly since iOS's
/// BGTaskScheduler is opportunistic and offers no reliable minimum
/// interval on its own.
///
/// Also runs a gym/photo reminder **catch-up** check on every resume (and
/// on [start]). This exists because some Android OEMs — observed directly
/// on a Samsung OneUI device — silently drop the scheduled-alarm broadcast
/// that's supposed to show these reminders, even though the alarm itself
/// fires exactly on time (confirmed via `adb shell dumpsys alarm`: the
/// broadcast is logged as delivered, but `flutter_local_notifications`'
/// receiver never actually runs, so nothing gets posted). There's no way
/// to fix that from Dart — it's an OS-level background-execution
/// restriction. Catching up on resume is the mitigation: if today's
/// scheduled time has already passed and we haven't shown it yet today,
/// show it immediately instead, so a reminder is never silently missed.
class AppLifecycleSyncTrigger extends WidgetsBindingObserver {
  final SyncQueue _syncQueue;
  final ConnectivityMonitor _connectivityMonitor;
  final NotificationService _notificationService;
  final SettingsRepository _settingsRepository;
  final FlowRepository _flowRepository;
  StreamSubscription<bool>? _connectivitySubscription;

  AppLifecycleSyncTrigger(
    this._syncQueue,
    this._connectivityMonitor,
    this._notificationService,
    this._settingsRepository,
    this._flowRepository,
  );

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = _connectivityMonitor
        .onConnectivityChanged()
        .listen((isOnline) {
          if (isOnline) _syncQueue.processPendingUploads();
        });
    _catchUpDueReminders();
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncQueue.processPendingUploads();
      _catchUpDueReminders();
    }
  }

  Future<void> _catchUpDueReminders() async {
    final now = DateTime.now();
    // Reminders follow the Active Flow — none running, nothing is due.
    final flow = _flowRepository.getCurrent(now);
    if (flow == null || flowStatusOn(flow, now) != FlowStatus.active) return;
    final settings = _settingsRepository.getOrCreate();
    final today = DateTime(now.year, now.month, now.day);
    final todayMinutesOfDay = now.hour * 60 + now.minute;
    final todayWeekdayIndex = now.weekday % 7; // 0=Sunday..6=Saturday

    var changed = false;

    if (flow.gymWeekdays[todayWeekdayIndex] &&
        todayMinutesOfDay >= flow.gymTimeMinutesOfDay &&
        !_isSameDay(settings.lastGymCatchUpAt, today)) {
      await _notificationService.showImmediateGymReminder();
      settings.lastGymCatchUpAt = today;
      changed = true;
    }

    if (flow.photoWeekdays[todayWeekdayIndex] &&
        todayMinutesOfDay >= flow.photoTimeMinutesOfDay &&
        !_isSameDay(settings.lastPhotoCatchUpAt, today)) {
      await _notificationService.showImmediatePhotoReminder();
      settings.lastPhotoCatchUpAt = today;
      changed = true;
    }

    if (changed) {
      await _settingsRepository.save(settings);
    }
  }

  bool _isSameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;
}
