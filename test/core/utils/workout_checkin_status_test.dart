import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/core/utils/workout_checkin_status.dart';

void main() {
  group('computeWorkoutCheckinStatus', () {
    test('nothing logged today', () {
      final status = computeWorkoutCheckinStatus(
        todaysLoggedAt: null,
        now: DateTime(2026, 8, 27, 12, 0),
      );
      expect(status, WorkoutCheckinStatus.notLoggedToday);
    });

    test('logged moments ago is undoable', () {
      final status = computeWorkoutCheckinStatus(
        todaysLoggedAt: DateTime(2026, 8, 27, 12, 0),
        now: DateTime(2026, 8, 27, 12, 5),
      );
      expect(status, WorkoutCheckinStatus.loggedUndoable);
    });

    test('exactly at the undo window boundary is still undoable', () {
      final status = computeWorkoutCheckinStatus(
        todaysLoggedAt: DateTime(2026, 8, 27, 12, 0),
        now: DateTime(2026, 8, 27, 12, 15),
      );
      expect(status, WorkoutCheckinStatus.loggedUndoable);
    });

    test('past the undo window is locked', () {
      final status = computeWorkoutCheckinStatus(
        todaysLoggedAt: DateTime(2026, 8, 27, 12, 0),
        now: DateTime(2026, 8, 27, 12, 16),
      );
      expect(status, WorkoutCheckinStatus.loggedLocked);
    });
  });
}
