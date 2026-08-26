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

  static int get photoReminder => AppConstants.photoNotificationId;
}
