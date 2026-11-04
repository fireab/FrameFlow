import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/services/flows/flow_status.dart';
import 'package:frameflow/services/storage/entities/flow_entity.dart';

void main() {
  FlowEntity flow({DateTime? end, DateTime? stoppedAt}) => FlowEntity(
    name: 'Cut',
    startDate: DateTime(2026, 1, 1),
    endDate: end ?? DateTime(2026, 3, 31),
    stoppedAt: stoppedAt,
    createdAt: DateTime(2025, 12, 20),
  );

  test('upcoming before the start date', () {
    expect(
      flowStatusOn(flow(), DateTime(2025, 12, 31, 23)),
      FlowStatus.upcoming,
    );
  });

  test('active from the start date', () {
    expect(flowStatusOn(flow(), DateTime(2026, 1, 1)), FlowStatus.active);
  });

  test('still active on the end date itself', () {
    expect(
      flowStatusOn(flow(), DateTime(2026, 3, 31, 23, 59)),
      FlowStatus.active,
    );
  });

  test('completed from the day after the end date', () {
    expect(flowStatusOn(flow(), DateTime(2026, 4, 1)), FlowStatus.completed);
  });

  test('stopped wins over the dates', () {
    final stopped = flow(stoppedAt: DateTime(2026, 2, 1));
    expect(flowStatusOn(stopped, DateTime(2026, 2, 2)), FlowStatus.stopped);
    expect(flowStatusOn(stopped, DateTime(2026, 5, 1)), FlowStatus.stopped);
  });

  test('a converted Flow with no end date stays active', () {
    final converted = FlowEntity(
      name: 'My first Flow',
      startDate: DateTime(2025, 6, 1),
      createdAt: DateTime(2026, 11, 4),
    );
    expect(flowStatusOn(converted, DateTime(2030, 1, 1)), FlowStatus.active);
  });

  test('only Active and Upcoming count as current', () {
    expect(isCurrentFlow(flow(), DateTime(2025, 12, 1)), isTrue);
    expect(isCurrentFlow(flow(), DateTime(2026, 2, 1)), isTrue);
    expect(isCurrentFlow(flow(), DateTime(2026, 4, 1)), isFalse);
    expect(
      isCurrentFlow(
        flow(stoppedAt: DateTime(2026, 2, 1)),
        DateTime(2026, 2, 2),
      ),
      isFalse,
    );
  });
}
