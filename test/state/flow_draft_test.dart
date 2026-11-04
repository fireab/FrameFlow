import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/services/flows/reveal_dates.dart';
import 'package:frameflow/state/flow_draft.dart';

void main() {
  test('a fresh draft is a valid 90-day Flow starting today', () {
    final draft = FlowDraft.startingToday();
    final today = dateOnly(DateTime.now());
    expect(draft.start, today);
    expect(flowLengthDays(draft.start, draft.end), 90);
    expect(validateRevealDates(draft.start, draft.end, draft.reveals), isNull);
    expect(draft.hasAbout, isFalse);
    expect(draft.hasPhotoDay, isTrue);
  });

  test('toEntity trims text, drops an empty expected result, packs days', () {
    final start = DateTime(2026, 1, 1);
    final end = DateTime(2026, 3, 31);
    final draft = FlowDraft(
      name: '  Summer cut ',
      purpose: ' Lean out ',
      expectedResult: '   ',
      start: start,
      end: end,
      reveals: spreadRevealDates(start, end, 2),
      gymWeekdays: [false, true, false, true, false, true, false],
      photoWeekdays: [true, false, false, false, false, false, false],
      maxPhotosPerDay: 2,
    );
    final flow = draft.toEntity();
    expect(flow.name, 'Summer cut');
    expect(flow.purpose, 'Lean out');
    expect(flow.expectedResult, isNull);
    expect(flow.endDate, end);
    expect(flow.revealDayKeys.last, dayKey(end));
    expect(flow.gymWeekdaysMask, 0x2A);
    expect(flow.photoWeekdaysMask, 0x01);
    expect(flow.maxPhotosPerDay, 2);
    expect(flow.usesRevealDates, isTrue);
  });
}
