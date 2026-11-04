import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/services/notifications/flow_reminder_plan.dart';

void main() {
  // 2026-11-04 is a Wednesday.
  final today = DateTime(2026, 11, 4, 15);
  const mondaysAndWednesdays = [false, true, false, true, false, false, false];

  test('only matching weekdays within the horizon', () {
    final days = oneShotReminderDays(
      weekdays: mondaysAndWednesdays,
      start: DateTime(2026, 10, 1),
      end: DateTime(2027, 1, 1),
      today: today,
      horizonDays: 14,
    );
    expect(days.map((d) => d.day), [
      DateTime(2026, 11, 4),
      DateTime(2026, 11, 9),
      DateTime(2026, 11, 11),
      DateTime(2026, 11, 16),
      DateTime(2026, 11, 18),
    ]);
    expect(days.map((d) => d.dayOffset), [0, 5, 7, 12, 14]);
  });

  test('stops at the end date — no reminders after the Flow ends', () {
    final days = oneShotReminderDays(
      weekdays: mondaysAndWednesdays,
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 11, 10),
      today: today,
      horizonDays: 14,
    );
    expect(days.map((d) => d.day), [
      DateTime(2026, 11, 4),
      DateTime(2026, 11, 9),
    ]);
  });

  test('an upcoming Flow gets reminders only from its start date', () {
    final days = oneShotReminderDays(
      weekdays: mondaysAndWednesdays,
      start: DateTime(2026, 11, 10),
      end: DateTime(2027, 1, 1),
      today: today,
      horizonDays: 14,
    );
    expect(days.first.day, DateTime(2026, 11, 11));
  });

  test('a Flow that already ended gets none', () {
    expect(
      oneShotReminderDays(
        weekdays: mondaysAndWednesdays,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 10, 31),
        today: today,
        horizonDays: 14,
      ),
      isEmpty,
    );
  });

  test('upcomingRevealDays keeps today and later, with their indexes', () {
    final reveals = upcomingRevealDays(
      reveals: [
        DateTime(2026, 10, 20),
        DateTime(2026, 11, 4),
        DateTime(2026, 11, 18),
      ],
      today: today,
    );
    expect(reveals.map((r) => r.index), [1, 2]);
    expect(reveals.first.day, DateTime(2026, 11, 4));
  });
}
