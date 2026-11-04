import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/flows/legacy_plan_migration.dart';
import 'package:frameflow/services/storage/entities/photo_entity.dart';
import 'package:frameflow/services/storage/repositories/flow_repository.dart';
import 'package:frameflow/services/storage/repositories/photo_repository.dart';
import 'package:frameflow/services/storage/repositories/settings_repository.dart';
import 'package:frameflow/services/storage/repositories/workout_log_repository.dart';

void main() {
  late Directory tempDir;
  late Store store;
  late FlowRepository flowRepository;
  late SettingsRepository settingsRepository;
  late PhotoRepository photoRepository;
  late WorkoutLogRepository workoutLogRepository;
  late LegacyPlanMigration migration;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('frameflow-test-migration');
    store = await openStore(directory: tempDir.path);
    flowRepository = FlowRepository(store);
    settingsRepository = SettingsRepository(store);
    photoRepository = PhotoRepository(store);
    workoutLogRepository = WorkoutLogRepository(store);
    migration = LegacyPlanMigration(
      flowRepository: flowRepository,
      settingsRepository: settingsRepository,
      photoRepository: photoRepository,
      workoutLogRepository: workoutLogRepository,
    );
  });

  tearDown(() {
    store.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<int> insertPhoto(DateTime capturedAt) => photoRepository.insert(
    PhotoEntity(
      capturedAt: capturedAt,
      unlockDate: capturedAt.add(const Duration(days: 30)),
      workoutCountAtCapture: 0,
      lockRuleTypeSnapshot: 'fixedDuration',
      notificationId: 10001,
    ),
  );

  test(
    'converts the single plan into a first Flow with its schedule',
    () async {
      final settings = settingsRepository.getOrCreate()
        ..gymWeekdaysMask = 0x2A
        ..gymTimeMinutesOfDay = 18 * 60
        ..photoWeekdaysMask = 0x01
        ..photoTimeMinutesOfDay = 7 * 60
        ..maxPhotosPerDay = 2
        ..trackingStartedAt = DateTime(2026, 3, 10, 14, 5);
      await settingsRepository.save(settings);

      await migration.run();

      final flows = flowRepository.getAll();
      expect(flows, hasLength(1));
      final flow = flows.single;
      expect(flow.name, 'My first Flow');
      expect(flow.startDate, DateTime(2026, 3, 10));
      expect(flow.endDate, isNull);
      expect(flow.revealDayKeys, isEmpty);
      expect(flow.gymWeekdaysMask, 0x2A);
      expect(flow.gymTimeMinutesOfDay, 18 * 60);
      expect(flow.photoWeekdaysMask, 0x01);
      expect(flow.photoTimeMinutesOfDay, 7 * 60);
      expect(flow.maxPhotosPerDay, 2);
    },
  );

  test(
    'starts the Flow at the earliest activity if it predates tracking',
    () async {
      final settings = settingsRepository.getOrCreate()
        ..trackingStartedAt = DateTime(2026, 3, 10);
      await settingsRepository.save(settings);
      await insertPhoto(DateTime(2026, 2, 20, 9));

      await migration.run();

      expect(flowRepository.getAll().single.startDate, DateTime(2026, 2, 20));
    },
  );

  test('ties existing photos and check-ins to the converted Flow', () async {
    final photoId = await insertPhoto(DateTime(2026, 3, 12));
    final workout = await workoutLogRepository.logWorkout(
      at: DateTime(2026, 3, 13),
    );

    await migration.run();

    final flowId = flowRepository.getAll().single.id;
    expect(photoRepository.getById(photoId)!.flowId, flowId);
    expect(
      workoutLogRepository
          .getAll()
          .singleWhere((w) => w.id == workout!.id)
          .flowId,
      flowId,
    );
  });

  test(
    'running again creates no second Flow but tags new untagged rows',
    () async {
      await migration.run();
      final photoId = await insertPhoto(DateTime(2026, 4, 1));

      await migration.run();

      final flows = flowRepository.getAll();
      expect(flows, hasLength(1));
      expect(photoRepository.getById(photoId)!.flowId, flows.single.id);
    },
  );
}
