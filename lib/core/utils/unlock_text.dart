import '../../services/storage/entities/photo_entity.dart';

/// Normalizes both timestamps to their calendar date before diffing, so
/// every photo captured on the same calendar day gets the exact same
/// "Day N" regardless of time-of-day — raw-timestamp diffing could
/// otherwise disagree by one for a same-day photo captured earlier in the
/// day than [firstCaptureAt]'s own time-of-day.
int dayNumber(PhotoEntity photo, DateTime firstCaptureAt) {
  final photoDay = DateTime(photo.capturedAt.year, photo.capturedAt.month, photo.capturedAt.day);
  final firstDay = DateTime(firstCaptureAt.year, firstCaptureAt.month, firstCaptureAt.day);
  return photoDay.difference(firstDay).inDays + 1;
}

String dayLabel(PhotoEntity photo, DateTime firstCaptureAt) => 'Day ${dayNumber(photo, firstCaptureAt)}';

String? daysUntilUnlockText(PhotoEntity photo) {
  final unlockDate = photo.unlockDate;
  if (unlockDate == null) return null;
  final days = unlockDate.difference(DateTime.now()).inDays + 1;
  if (days <= 0) return null;
  return '$days day${days == 1 ? '' : 's'} left';
}
