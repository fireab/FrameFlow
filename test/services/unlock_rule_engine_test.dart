import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/lock/unlock_rule_engine.dart';
import 'package:frameflow/services/storage/entities/photo_entity.dart';
import 'package:frameflow/services/storage/entities/settings_entity.dart';
import 'package:frameflow/services/storage/repositories/photo_repository.dart';
import 'package:frameflow/services/storage/repositories/workout_log_repository.dart';

void main() {
  late Directory tempDir;
  late Store store;
  late PhotoRepository photoRepository;
  late WorkoutLogRepository workoutLogRepository;
  late UnlockRuleEngine engine;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('frameflow-test-db');
    store = await openStore(directory: tempDir.path);
    photoRepository = PhotoRepository(store);
    workoutLogRepository = WorkoutLogRepository(store);
    engine = UnlockRuleEngine(photoRepository, workoutLogRepository);
  });

  tearDown(() {
    store.close();
    tempDir.deleteSync(recursive: true);
  });

  PhotoEntity samplePhoto({
    required String lockRuleTypeSnapshot,
    int workoutCountAtCapture = 0,
    int? milestoneThresholdSnapshot,
    DateTime? unlockDate,
  }) {
    return PhotoEntity(
      capturedAt: DateTime(2026, 1, 1),
      unlockDate: unlockDate,
      workoutCountAtCapture: workoutCountAtCapture,
      lockRuleTypeSnapshot: lockRuleTypeSnapshot,
      milestoneThresholdSnapshot: milestoneThresholdSnapshot,
      notificationId: 10001,
    );
  }

  group('computeUnlockDate — fixedDuration', () {
    test('adds the configured number of days to the capture time', () {
      final settings = SettingsEntity(
        lockRuleType: 'fixedDuration',
        lockRuleFixedDurationDays: 30,
      );
      final capturedAt = DateTime(2026, 1, 1, 9, 0);
      final result = engine.computeUnlockDate(
        capturedAt: capturedAt,
        settings: settings,
      );
      expect(result, DateTime(2026, 1, 31, 9, 0));
    });
  });

  group('computeUnlockDate — fixedDate', () {
    test('preset "1st": jumps to next month when captured after the 1st', () {
      final settings = SettingsEntity(
        lockRuleType: 'fixedDate',
        lockRuleFixedDayOfMonthPresetIndex: 0, // 1st
      );
      final result = engine.computeUnlockDate(
        capturedAt: DateTime(2026, 3, 15),
        settings: settings,
      );
      expect(result, DateTime(2026, 4, 1));
    });

    test('preset "15th": same month when captured before the 15th', () {
      final settings = SettingsEntity(
        lockRuleType: 'fixedDate',
        lockRuleFixedDayOfMonthPresetIndex: 1, // 15th
      );
      final result = engine.computeUnlockDate(
        capturedAt: DateTime(2026, 3, 1),
        settings: settings,
      );
      expect(result, DateTime(2026, 3, 15));
    });

    test('preset "Last day": clamps correctly across a short February', () {
      final settings = SettingsEntity(
        lockRuleType: 'fixedDate',
        lockRuleFixedDayOfMonthPresetIndex: 2, // last day
      );
      final result = engine.computeUnlockDate(
        capturedAt: DateTime(2026, 2, 1),
        settings: settings,
      );
      // 2026 is not a leap year -> February has 28 days.
      expect(result, DateTime(2026, 2, 28));
    });

    test('rolls over the year boundary from December', () {
      final settings = SettingsEntity(
        lockRuleType: 'fixedDate',
        lockRuleFixedDayOfMonthPresetIndex: 0, // 1st
      );
      final result = engine.computeUnlockDate(
        capturedAt: DateTime(2026, 12, 5),
        settings: settings,
      );
      expect(result, DateTime(2027, 1, 1));
    });
  });

  group('computeUnlockDate — milestone', () {
    test('returns null — no timestamp exists until the count is met', () {
      final settings = SettingsEntity(
        lockRuleType: 'milestone',
        lockRuleMilestoneThreshold: 12,
      );
      final result = engine.computeUnlockDate(
        capturedAt: DateTime(2026, 1, 1),
        settings: settings,
      );
      expect(result, isNull);
    });
  });

  group('reevaluateMilestones', () {
    test('unlocks a milestone photo once the threshold is met, leaves others locked', () async {
      final metPhoto = samplePhoto(
        lockRuleTypeSnapshot: 'milestone',
        workoutCountAtCapture: 0,
        milestoneThresholdSnapshot: 3,
      );
      final notMetPhoto = samplePhoto(
        lockRuleTypeSnapshot: 'milestone',
        workoutCountAtCapture: 0,
        milestoneThresholdSnapshot: 10,
      );
      final metId = await photoRepository.insert(metPhoto);
      final notMetId = await photoRepository.insert(notMetPhoto);

      PhotoEntity? unlockedCallbackPhoto;
      engine.onMilestoneUnlocked = (p) => unlockedCallbackPhoto = p;

      // One check-in per calendar day now — three distinct days, not three
      // taps on the same day, since the latter would just no-op twice.
      await workoutLogRepository.logWorkout(at: DateTime(2026, 1, 1));
      await workoutLogRepository.logWorkout(at: DateTime(2026, 1, 2));
      await workoutLogRepository.logWorkout(at: DateTime(2026, 1, 3));
      await engine.reevaluateMilestones();

      final metAfter = photoRepository.getById(metId)!;
      final notMetAfter = photoRepository.getById(notMetId)!;

      expect(metAfter.unlockDate, isNotNull);
      expect(engine.isUnlocked(metAfter), isTrue);
      expect(notMetAfter.unlockDate, isNull);
      expect(unlockedCallbackPhoto?.id, metId);
    });

    test(
      'does not re-fire the callback for an already-unlocked photo',
      () async {
        final photo = samplePhoto(
          lockRuleTypeSnapshot: 'milestone',
          workoutCountAtCapture: 0,
          milestoneThresholdSnapshot: 1,
        );
        await photoRepository.insert(photo);

        var callCount = 0;
        engine.onMilestoneUnlocked = (_) => callCount++;

        await workoutLogRepository.logWorkout();
        await engine.reevaluateMilestones();
        await workoutLogRepository.logWorkout();
        await engine.reevaluateMilestones();

        expect(callCount, 1);
      },
    );
  });
}
