import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/sync/connectivity_monitor.dart';
import '../services/sync/sync_queue.dart';

/// Two of the three sync triggers described in the plan (the third is the
/// `workmanager` periodic task, which runs independently of the app's UI
/// lifecycle): sync immediately when connectivity comes back while the
/// app is foregrounded, and sync again whenever the app is resumed — a
/// safety net that keeps the queue draining promptly since iOS's
/// BGTaskScheduler is opportunistic and offers no reliable minimum
/// interval on its own.
class AppLifecycleSyncTrigger extends WidgetsBindingObserver {
  final SyncQueue _syncQueue;
  final ConnectivityMonitor _connectivityMonitor;
  StreamSubscription<bool>? _connectivitySubscription;

  AppLifecycleSyncTrigger(this._syncQueue, this._connectivityMonitor);

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = _connectivityMonitor.onConnectivityChanged().listen((isOnline) {
      if (isOnline) _syncQueue.processPendingUploads();
    });
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncQueue.processPendingUploads();
    }
  }
}
