import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/flows/flow_service.dart';
import 'package:frameflow/services/storage/entities/flow_entity.dart';
import 'package:frameflow/services/storage/entities/photo_entity.dart';
import 'package:frameflow/services/storage/repositories/flow_repository.dart';
import 'package:frameflow/services/storage/repositories/photo_repository.dart';

void main() {
  late Directory tempDir;
  late Store store;
  late FlowRepository flowRepository;
  late PhotoRepository photoRepository;
  late FlowService service;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('frameflow-test-flowsvc');
    store = await openStore(directory: tempDir.path);
    flowRepository = FlowRepository(store);
    photoRepository = PhotoRepository(store);
    service = FlowService(
      flowRepository: flowRepository,
      photoRepository: photoRepository,
    );
  });

  tearDown(() {
    store.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<FlowEntity> insertFlow({
    required DateTime start,
    required DateTime? end,
  }) async {
    final flow = FlowEntity(
      name: 'Cut',
      startDate: start,
      endDate: end,
      createdAt: start,
    );
    flow.id = await flowRepository.insert(flow);
    return flow;
  }

  Future<int> insertPhoto({
    required int flowId,
    DateTime? unlockDate,
    String rule = 'reveal',
  }) => photoRepository.insert(
    PhotoEntity(
      capturedAt: DateTime(2026, 1, 5),
      unlockDate: unlockDate,
      workoutCountAtCapture: 0,
      lockRuleTypeSnapshot: rule,
      notificationId: 10001,
      flowId: flowId,
    ),
  );

  group('stopFlow', () {
    test('requires a reason', () async {
      final flow = await insertFlow(
        start: DateTime(2026, 1, 1),
        end: DateTime(2099, 1, 1),
      );
      expect(
        () => service.stopFlow(flow, '   '),
        throwsA(isA<StopReasonRequiredException>()),
      );
      expect(flowRepository.getById(flow.id)!.stoppedAt, isNull);
    });

    test(
      'records the reason and unlocks only that Flow\'s locked photos',
      () async {
        final flow = await insertFlow(
          start: DateTime(2026, 1, 1),
          end: DateTime(2099, 1, 1),
        );
        final other = await insertFlow(
          start: DateTime(2025, 1, 1),
          end: DateTime(2099, 1, 1),
        );
        final lockedId = await insertPhoto(
          flowId: flow.id,
          unlockDate: DateTime(2099, 1, 1),
        );
        final alreadyUnlocked = DateTime(2026, 1, 20);
        final unlockedId = await insertPhoto(
          flowId: flow.id,
          unlockDate: alreadyUnlocked,
        );
        final otherId = await insertPhoto(
          flowId: other.id,
          unlockDate: DateTime(2099, 1, 1),
        );

        await service.stopFlow(flow, '  Injured my knee ');

        final stopped = flowRepository.getById(flow.id)!;
        expect(stopped.stoppedAt, isNotNull);
        expect(stopped.stopReason, 'Injured my knee');
        expect(photoRepository.getById(lockedId)!.isLocked, isFalse);
        expect(
          photoRepository.getById(unlockedId)!.unlockDate,
          alreadyUnlocked,
        );
        expect(photoRepository.getById(otherId)!.isLocked, isTrue);
      },
    );
  });

  test('capUnlocksAtCompletion pulls late or undated unlocks to the day '
      'after the end date', () async {
    final flow = await insertFlow(
      start: DateTime(2026, 1, 1),
      end: DateTime(2026, 3, 31),
    );
    final lateId = await insertPhoto(
      flowId: flow.id,
      unlockDate: DateTime(2026, 6, 1),
      rule: 'fixedDuration',
    );
    final milestoneId = await insertPhoto(flowId: flow.id, rule: 'milestone');
    final earlyDate = DateTime(2026, 2, 1);
    final earlyId = await insertPhoto(flowId: flow.id, unlockDate: earlyDate);

    await service.capUnlocksAtCompletion(flow);

    expect(photoRepository.getById(lateId)!.unlockDate, DateTime(2026, 4, 1));
    expect(
      photoRepository.getById(milestoneId)!.unlockDate,
      DateTime(2026, 4, 1),
    );
    expect(photoRepository.getById(earlyId)!.unlockDate, earlyDate);
  });

  group('archive', () {
    test('refuses an active Flow', () async {
      final flow = await insertFlow(
        start: DateTime(2026, 1, 1),
        end: DateTime(2099, 1, 1),
      );
      expect(() => service.archive(flow), throwsStateError);
    });

    test('archives a stopped Flow and can unarchive it', () async {
      final flow = await insertFlow(
        start: DateTime(2026, 1, 1),
        end: DateTime(2099, 1, 1),
      );
      await service.stopFlow(flow, 'Changed goal');

      await service.archive(flow);
      expect(flowRepository.getById(flow.id)!.isArchived, isTrue);

      await service.unarchive(flow);
      expect(flowRepository.getById(flow.id)!.isArchived, isFalse);
    });
  });
}
