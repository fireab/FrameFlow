import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/backup/backup_models.dart';
import 'package:frameflow/services/storage/entities/flow_entity.dart';
import 'package:frameflow/services/storage/entities/photo_entity.dart';
import 'package:frameflow/services/storage/entities/workout_log_entity.dart';
import 'package:frameflow/services/storage/repositories/flow_repository.dart';

void main() {
  const settings = SettingsBackupItem(
    profileName: 'Sam',
    gymWeekdaysMask: 0x2A,
    gymTimeMinutesOfDay: 1020,
    photoWeekdaysMask: 1,
    photoTimeMinutesOfDay: 480,
    maxPhotosPerDay: 1,
    lockRuleType: 'fixedDuration',
  );

  FlowEntity flow() => FlowEntity(
    id: 7,
    name: 'Cut',
    purpose: 'Lean out',
    expectedResult: 'Abs',
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 3, 31),
    revealDayKeys: [20260130, 20260301, 20260331],
    gymWeekdaysMask: 0x2A,
    photoWeekdaysMask: 1,
    stoppedAt: DateTime(2026, 2, 10, 9),
    stopReason: 'Injury',
    archivedAt: DateTime(2026, 2, 11),
    createdAt: DateTime(2025, 12, 30),
  );

  test('a version-2 payload round-trips Flows and flowIds through JSON', () {
    final payload = BackupPayload(
      settings: settings,
      flows: [FlowBackupItem.fromEntity(flow())],
      photos: [
        PhotoBackupItem.fromEntity(
          PhotoEntity(
            capturedAt: DateTime(2026, 1, 5),
            workoutCountAtCapture: 0,
            lockRuleTypeSnapshot: 'reveal',
            notificationId: 10001,
            flowId: 7,
          ),
        ),
      ],
      workoutLogs: [
        WorkoutLogBackupItem.fromEntity(
          WorkoutLogEntity(loggedAt: DateTime(2026, 1, 6), flowId: 7),
        ),
      ],
      weightEntries: const [],
    );

    final json = jsonDecode(jsonEncode(payload.toJson()));
    expect(json['formatVersion'], 2);
    final restored = BackupPayload.fromJson(json as Map<String, dynamic>);

    final f = restored.flows.single.toEntity();
    expect(f.id, 0, reason: 'restored Flows get a fresh id');
    expect(f.name, 'Cut');
    expect(f.expectedResult, 'Abs');
    expect(f.endDate, DateTime(2026, 3, 31));
    expect(f.revealDayKeys, [20260130, 20260301, 20260331]);
    expect(f.stopReason, 'Injury');
    expect(f.isArchived, isTrue);

    final flowIdMap = {7: 42};
    expect(restored.photos.single.toEntity(flowIdMap).flowId, 42);
    expect(restored.workoutLogs.single.toEntity(flowIdMap).flowId, 42);
  });

  test('a version-1 payload (before Flows) still restores', () {
    final v1 = {
      'formatVersion': 1,
      'settings': settings.toJson(),
      'photos': [
        {
          'capturedAt': '2025-06-01T08:00:00.000',
          'unlockDate': '2025-07-01T08:00:00.000',
          'isUploaded': true,
          'workoutCountAtCapture': 3,
          'lockRuleTypeSnapshot': 'fixedDuration',
          'notificationId': 10001,
        },
      ],
      'workoutLogs': [
        {'loggedAt': '2025-06-02T18:00:00.000', 'source': 'manualCheckIn'},
      ],
    };

    final restored = BackupPayload.fromJson(v1);
    expect(restored.flows, isEmpty);
    expect(restored.photos.single.toEntity().flowId, 0);
    expect(restored.workoutLogs.single.toEntity().flowId, 0);
    expect(restored.weightEntries, isEmpty);
  });

  test('FlowRepository.restoreAll maps backed-up ids to new ones', () async {
    final dir = Directory.systemTemp.createTempSync('frameflow-test-restore');
    final store = await openStore(directory: dir.path);
    try {
      final repo = FlowRepository(store);
      final map = await repo.restoreAll({7: flow(), 9: flow()..name = 'Bulk'});

      expect(map.keys, [7, 9]);
      expect(repo.getById(map[7]!)!.name, 'Cut');
      expect(repo.getById(map[9]!)!.name, 'Bulk');
      expect(repo.count(), 2);
    } finally {
      store.close();
      dir.deleteSync(recursive: true);
    }
  });
}
