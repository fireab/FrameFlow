import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../lock/unlock_rule_engine.dart';
import '../storage/entities/photo_entity.dart';
import '../storage/entities/settings_entity.dart';
import 'notification_ids.dart';

/// SRS FR-3.*: local OS alarms for Gym Time, Photo Time, and per-photo
/// Unlock Alerts. All scheduling goes through [rescheduleAllFromDb] as the
/// single idempotent resync point (startup, after any schedule/lock-rule
/// edit, and after backup restore) rather than being scattered across
/// call sites.
class NotificationService {
  static const AndroidNotificationChannel _gymChannel =
      AndroidNotificationChannel(
        'gym_channel',
        'Gym reminders',
        description: 'Reminds you when it\'s time to hit the gym.',
      );
  static const AndroidNotificationChannel _photoChannel =
      AndroidNotificationChannel(
        'photo_channel',
        'Photo reminders',
        description: 'Reminds you when it\'s time for your progress photo.',
      );
  static const AndroidNotificationChannel _unlockChannel =
      AndroidNotificationChannel(
        _unlockChannelId,
        _unlockChannelName,
        description: 'Tells you when a locked photo becomes viewable.',
      );

  final FlutterLocalNotificationsPlugin _plugin;
  bool _exactAlarmsGranted = false;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Must run before any scheduling call — timezone init first (a very
  /// easy step to skip that silently produces wrong-time notifications),
  /// then channel creation and permission requests.
  Future<void> init() async {
    tz_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localTimezone.identifier));

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(_gymChannel);
      await androidPlugin.createNotificationChannel(_photoChannel);
      await androidPlugin.createNotificationChannel(_unlockChannel);
      await androidPlugin.requestNotificationsPermission();
      _exactAlarmsGranted =
          await androidPlugin.requestExactAlarmsPermission() ?? false;
    }
  }

  /// Falls back to inexact scheduling rather than failing to schedule at
  /// all when the user has denied the exact-alarm permission.
  AndroidScheduleMode get _scheduleMode => _exactAlarmsGranted
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// Fired by `AppLifecycleSyncTrigger`'s catch-up check when today's gym
  /// time has already passed but the scheduled background alarm never
  /// actually surfaced a notification (observed OEM background-restriction
  /// gap — see that class's doc comment). A plain `.show()`, not
  /// `zonedSchedule` — this fires immediately, there's nothing to wait for.
  Future<void> showImmediateGymReminder() => _plugin.show(
    NotificationIds.gymCatchUp,
    'Gym time',
    "It's time to hit the gym.",
    NotificationDetails(
      android: AndroidNotificationDetails(_gymChannel.id, _gymChannel.name),
    ),
  );

  Future<void> showImmediatePhotoReminder() => _plugin.show(
    NotificationIds.photoCatchUp,
    'Photo time',
    'Time for your progress photo.',
    NotificationDetails(
      android: AndroidNotificationDetails(_photoChannel.id, _photoChannel.name),
    ),
  );

  Future<void> scheduleGymReminders(
    List<bool> weekdays,
    int minutesOfDay,
  ) async {
    for (var weekdayIndex = 0; weekdayIndex < 7; weekdayIndex++) {
      final id = NotificationIds.gymReminder(weekdayIndex);
      if (!weekdays[weekdayIndex]) {
        await _plugin.cancel(id);
        continue;
      }
      await _scheduleWeekly(
        id: id,
        weekdayIndex: weekdayIndex,
        minutesOfDay: minutesOfDay,
        channel: _gymChannel,
        title: 'Gym time',
        body: "It's time to hit the gym.",
      );
    }
  }

  Future<void> schedulePhotoReminders(
    List<bool> weekdays,
    int minutesOfDay,
  ) async {
    for (var weekdayIndex = 0; weekdayIndex < 7; weekdayIndex++) {
      final id = NotificationIds.photoReminder(weekdayIndex);
      if (!weekdays[weekdayIndex]) {
        await _plugin.cancel(id);
        continue;
      }
      await _scheduleWeekly(
        id: id,
        weekdayIndex: weekdayIndex,
        minutesOfDay: minutesOfDay,
        channel: _photoChannel,
        title: 'Photo time',
        body: 'Time for your progress photo.',
      );
    }
  }

  /// Fixed-duration/fixed-date photos only — milestone photos have no
  /// timestamp to schedule against until [UnlockRuleEngine.reevaluateMilestones]
  /// actually unlocks them, at which point [showImmediateUnlockAlert] fires
  /// instead.
  Future<void> scheduleUnlockAlert(PhotoEntity photo) async {
    final unlockDate = photo.unlockDate;
    if (unlockDate == null) return;

    final scheduled = tz.TZDateTime.from(unlockDate, tz.local);
    if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) {
      // Already due — show it immediately instead of scheduling into the
      // past, which `zonedSchedule` rejects.
      await showImmediateUnlockAlert(photo);
      return;
    }

    await _plugin.zonedSchedule(
      photo.notificationId,
      'Photo unlocked',
      'A progress photo is ready to view.',
      scheduled,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _unlockChannelId,
          _unlockChannelName,
        ),
      ),
      androidScheduleMode: _scheduleMode,
    );
  }

  Future<void> showImmediateUnlockAlert(PhotoEntity photo) async {
    await _plugin.show(
      photo.notificationId,
      'Photo unlocked',
      'A progress photo is ready to view.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _unlockChannelId,
          _unlockChannelName,
        ),
      ),
    );
  }

  Future<void> cancelUnlockAlert(int notificationId) =>
      _plugin.cancel(notificationId);

  /// The single idempotent resync point — call on app startup, after any
  /// schedule/lock-rule edit, and after a backup restore. Milestone photos
  /// are deliberately excluded: they're event-driven (see
  /// [UnlockRuleEngine]), not schedule-driven.
  Future<void> rescheduleAllFromDb({
    required SettingsEntity settings,
    required List<PhotoEntity> allPhotos,
  }) async {
    await scheduleGymReminders(
      settings.gymWeekdays,
      settings.gymTimeMinutesOfDay,
    );
    await schedulePhotoReminders(
      settings.photoWeekdays,
      settings.photoTimeMinutesOfDay,
    );

    for (final photo in allPhotos) {
      final isScheduledType =
          photo.lockRuleTypeSnapshot != LockRuleType.milestone.snapshotValue;
      if (isScheduledType && photo.isLocked) {
        await scheduleUnlockAlert(photo);
      }
    }
  }

  Future<void> _scheduleWeekly({
    required int id,
    required int weekdayIndex, // 0=Sunday..6=Saturday
    required int minutesOfDay,
    required AndroidNotificationChannel channel,
    required String title,
    required String body,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    // Dart's DateTime.weekday is 1=Monday..7=Sunday; the prototype (and our
    // SettingsEntity) use 0=Sunday..6=Saturday, so Sunday needs remapping.
    final targetDartWeekday = weekdayIndex == 0
        ? DateTime.sunday
        : weekdayIndex;

    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minutesOfDay ~/ 60,
      minutesOfDay % 60,
    );
    while (scheduled.weekday != targetDartWeekday || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      NotificationDetails(
        android: AndroidNotificationDetails(channel.id, channel.name),
      ),
      androidScheduleMode: _scheduleMode,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }
}

const String _unlockChannelId = 'unlock_channel';
const String _unlockChannelName = 'Unlock alerts';
