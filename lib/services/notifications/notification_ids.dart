import '../../core/constants.dart';

/// Fixed notification ids for the two recurring reminders, kept out of the
/// dynamic band ([AppConstants.dynamicNotificationIdStart]+) that
/// per-photo unlock alerts are allocated from.
class NotificationIds {
  NotificationIds._();

  /// One id per weekday (0=Sunday..6=Saturday), so each day's gym
  /// reminder can be independently scheduled/cancelled.
  static int gymReminder(int weekdayIndex) =>
      AppConstants.gymNotificationIdBase + weekdayIndex;

  /// One id per weekday, mirroring [gymReminder] — up to 3 of these can
  /// be scheduled at once now that Progress Photo Day is multi-select.
  static int photoReminder(int weekdayIndex) =>
      AppConstants.photoNotificationIdBase + weekdayIndex;

  /// Single fixed ids for the app-open/resume catch-up notifications
  /// (`AppLifecycleSyncTrigger`) — never scheduled, only ever `.show()`n
  /// immediately, so one id each is enough (no per-weekday band needed).
  static int get gymCatchUp => AppConstants.gymCatchUpNotificationId;
  static int get photoCatchUp => AppConstants.photoCatchUpNotificationId;
}
