import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/core/utils/capture_availability.dart';
import 'package:frameflow/services/storage/entities/flow_entity.dart';
import 'package:frameflow/services/storage/entities/photo_entity.dart';

void main() {
  // 2026-11-04 is a Wednesday (weekday index 3).
  final wednesday = DateTime(2026, 11, 4, 10);
  const wednesdayMask = 1 << 3;

  FlowEntity flow({
    DateTime? start,
    int photoMask = wednesdayMask,
    int maxPerDay = 1,
  }) => FlowEntity(
    name: 'Cut',
    startDate: start ?? DateTime(2026, 11, 1),
    endDate: DateTime(2026, 12, 31),
    photoWeekdaysMask: photoMask,
    maxPhotosPerDay: maxPerDay,
    createdAt: DateTime(2026, 10, 30),
  );

  PhotoEntity photoAt(DateTime at) => PhotoEntity(
    capturedAt: at,
    workoutCountAtCapture: 0,
    lockRuleTypeSnapshot: 'reveal',
    notificationId: 10001,
  );

  test('blocked with no current Flow', () {
    final result = checkCaptureAvailability(
      flow: null,
      allPhotos: const [],
      now: wednesday,
    );
    expect(result.canCapture, isFalse);
    expect(result.blockedReason, contains('active Flow'));
  });

  test('blocked before an upcoming Flow starts', () {
    final result = checkCaptureAvailability(
      flow: flow(start: DateTime(2026, 11, 10)),
      allPhotos: const [],
      now: wednesday,
    );
    expect(result.canCapture, isFalse);
    expect(result.blockedReason, contains('10/11/2026'));
  });

  test("blocked on a day that isn't one of the Flow's photo days", () {
    final result = checkCaptureAvailability(
      flow: flow(photoMask: 1), // Sunday only
      allPhotos: const [],
      now: wednesday,
    );
    expect(result.canCapture, isFalse);
  });

  test("blocked once the Flow's daily limit is reached", () {
    final result = checkCaptureAvailability(
      flow: flow(maxPerDay: 1),
      allPhotos: [photoAt(DateTime(2026, 11, 4, 8))],
      now: wednesday,
    );
    expect(result.canCapture, isFalse);
  });

  test("allowed on a photo day of an active Flow under its limit", () {
    final result = checkCaptureAvailability(
      flow: flow(maxPerDay: 2),
      allPhotos: [photoAt(DateTime(2026, 11, 4, 8))],
      now: wednesday,
    );
    expect(result.canCapture, isTrue);
    expect(result.blockedReason, isNull);
  });
}
