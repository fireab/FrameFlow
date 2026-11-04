/// App-wide constants tied to SRS constraints — keep these centralized so
/// the 20MB Telegram ceiling and the 15MB compression target can never
/// silently drift apart between the compressor and the upload path.
class AppConstants {
  AppConstants._();

  static const String telegramApiBase = 'https://api.telegram.org';

  /// Telegram's own hard limit for files fetched back via the standard Bot
  /// API `getFile` endpoint (SRS 2.3.1). We must never let a photo exceed
  /// this or it becomes unrecoverable after upload.
  static const int telegramGetFileLimitBytes = 20 * 1024 * 1024;

  /// Compression target (SRS FR-4.2) — kept safely below the Telegram
  /// ceiling above.
  static const int compressedImageLimitBytes = 15 * 1024 * 1024;

  /// NFR 4.2: in-memory encrypt/decrypt of a 2-5MB image must stay under
  /// this on modern ARM hardware.
  static const Duration cryptoBudget = Duration(milliseconds: 100);

  static const Duration backoffBase = Duration(seconds: 30);
  static const double backoffFactor = 2.0;
  static const Duration backoffCap = Duration(hours: 6);

  static const String syncPeriodicTaskName = 'frameflow.sync.periodic';
  static const String syncOneOffTaskNamePrefix = 'frameflow.sync.oneoff.';

  /// How long the per-photo `workmanager` safety-net task waits before
  /// running, so it doesn't race the immediate foreground upload attempt.
  static const Duration syncOneOffInitialDelay = Duration(minutes: 2);

  // Fixed notification id bands so gym/photo reminders never collide with
  // per-photo unlock alerts (which are allocated dynamically starting at
  // [dynamicNotificationIdStart]).
  static const int gymNotificationIdBase = 1; // ids 1..7, one per weekday
  static const int photoNotificationIdBase =
      2000; // ids 2000..2006, one per weekday
  static const int gymCatchUpNotificationId = 1900;
  static const int photoCatchUpNotificationId = 1901;
  static const int dynamicNotificationIdStart = 10000;

  // Flow-bounded one-shot reminders and reveal alerts (see
  // `NotificationService.rescheduleAllFromDb`). Reminders are scheduled
  // day by day, only as far as [flowReminderHorizonDays] ahead and never
  // past the Flow's end date, so they stop on their own when it ends.
  static const int flowReminderHorizonDays = 14;
  static const int gymOneShotNotificationIdBase = 3000; // +day offset
  static const int photoOneShotNotificationIdBase = 3100; // +day offset
  static const int revealNotificationIdBase = 3200; // +reveal index
  static const int maxRevealNotifications = 64;
  static const int flowCompleteNotificationId = 3300;

  /// Reveals unlock at midnight, but the "Reveal day" alert waits for a
  /// civilized hour.
  static const int revealAlertMinutesOfDay = 9 * 60;
}
