import '../../services/flows/flow_status.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../../services/storage/entities/photo_entity.dart';

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int countPhotosCapturedOn(List<PhotoEntity> photos, DateTime day) =>
    photos.where((p) => isSameCalendarDay(p.capturedAt, day)).length;

/// 0=Sunday..6=Saturday, matching `SettingsEntity.photoWeekdays`' convention
/// — Dart's `DateTime.weekday` is 1=Monday..7=Sunday, so `% 7` maps Sunday
/// (7) to 0 and leaves Monday..Saturday (1..6) unchanged.
int todayWeekdayIndex() => DateTime.now().weekday % 7;

/// Mirrors the checks `CaptureFlowService.captureAndQueue` itself enforces
/// (see `NoActiveFlowException`, `DailyPhotoLimitReachedException`) — kept
/// here as a pure function so the Camera screen can gate the shutter
/// button on the exact same conditions before a capture is even attempted,
/// not just react to the service throwing after the fact. [flow] is the
/// current Flow (Active or Upcoming), or null when there is none.
({bool canCapture, String? blockedReason}) checkCaptureAvailability({
  required FlowEntity? flow,
  required List<PhotoEntity> allPhotos,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  if (flow == null) {
    return (
      canCapture: false,
      blockedReason: "You don't have an active Flow right now.",
    );
  }
  if (flowStatusOn(flow, at) == FlowStatus.upcoming) {
    final start = flow.startDate;
    return (
      canCapture: false,
      blockedReason:
          'Your Flow starts on ${start.day}/${start.month}/${start.year}.',
    );
  }
  if (!flow.photoWeekdays[at.weekday % 7]) {
    return (
      canCapture: false,
      blockedReason: "Today isn't one of your scheduled photo days.",
    );
  }
  final capturedToday = countPhotosCapturedOn(allPhotos, at);
  if (capturedToday >= flow.maxPhotosPerDay) {
    return (
      canCapture: false,
      blockedReason: "You've reached today's photo limit.",
    );
  }
  return (canCapture: true, blockedReason: null);
}
