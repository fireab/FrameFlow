import '../../services/storage/entities/photo_entity.dart';
import '../../services/storage/entities/settings_entity.dart';

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int countPhotosCapturedOn(List<PhotoEntity> photos, DateTime day) =>
    photos.where((p) => isSameCalendarDay(p.capturedAt, day)).length;

/// 0=Sunday..6=Saturday, matching `SettingsEntity.photoWeekdays`' convention
/// — Dart's `DateTime.weekday` is 1=Monday..7=Sunday, so `% 7` maps Sunday
/// (7) to 0 and leaves Monday..Saturday (1..6) unchanged.
int todayWeekdayIndex() => DateTime.now().weekday % 7;

/// Mirrors the check `CaptureFlowService.captureAndQueue` itself enforces
/// (see `DailyPhotoLimitReachedException`) — kept here as a pure function
/// so the Camera screen can gate the shutter button on the exact same
/// two conditions before a capture is even attempted, not just react to
/// the service throwing after the fact.
({bool canCapture, String? blockedReason}) checkCaptureAvailability({
  required SettingsEntity settings,
  required List<PhotoEntity> allPhotos,
}) {
  if (!settings.photoWeekdays[todayWeekdayIndex()]) {
    return (
      canCapture: false,
      blockedReason: "Today isn't one of your scheduled photo days.",
    );
  }
  final capturedToday = countPhotosCapturedOn(allPhotos, DateTime.now());
  if (capturedToday >= settings.maxPhotosPerDay) {
    return (
      canCapture: false,
      blockedReason: "You've reached today's photo limit.",
    );
  }
  return (canCapture: true, blockedReason: null);
}
