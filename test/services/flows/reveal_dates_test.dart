import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/services/flows/reveal_dates.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime(y, m, day);

  /// A Flow of [length] days starting Jan 1 2026, both ends included.
  DateTime endFor(int length) => addDays(d(2026, 1, 1), length - 1);

  group('maxRevealCount — 1 per 2 weeks, at least 1', () {
    for (final (length, expected) in [
      (7, 1),
      (13, 1),
      (14, 1),
      (27, 1),
      (28, 2),
      (30, 2),
      (60, 4),
      (90, 6),
      (180, 12),
    ]) {
      test('$length-day Flow allows $expected', () {
        expect(maxRevealCount(d(2026, 1, 1), endFor(length)), expected);
      });
    }
  });

  group('spreadRevealDates', () {
    test('a single reveal is the end date', () {
      expect(spreadRevealDates(d(2026, 1, 1), endFor(30), 1), [endFor(30)]);
    });

    test('90-day Flow, 3 reveals: evenly spread, last is the end date', () {
      final reveals = spreadRevealDates(d(2026, 1, 1), d(2026, 3, 31), 3);
      expect(reveals, [d(2026, 1, 30), d(2026, 3, 1), d(2026, 3, 31)]);
    });

    test('asking for more than allowed is clamped to the maximum', () {
      final reveals = spreadRevealDates(d(2026, 1, 1), endFor(30), 10);
      expect(reveals.length, 2);
      expect(reveals.last, endFor(30));
    });

    test('every spread is itself valid, for every length and count', () {
      final start = d(2026, 1, 1);
      for (var length = minFlowLengthDays; length <= 200; length++) {
        final end = endFor(length);
        for (var n = 1; n <= maxRevealCount(start, end); n++) {
          final reveals = spreadRevealDates(start, end, n);
          expect(
            validateRevealDates(start, end, reveals),
            isNull,
            reason: 'length $length, count $n → $reveals',
          );
        }
      }
    });

    test('is not thrown off by a DST change inside the Flow', () {
      // Spans the March DST switch in most northern-hemisphere zones.
      final reveals = spreadRevealDates(d(2026, 3, 1), d(2026, 4, 11), 3);
      expect(reveals, [d(2026, 3, 14), d(2026, 3, 28), d(2026, 4, 11)]);
    });
  });

  group('validateRevealDates', () {
    final start = d(2026, 1, 1);
    final end = d(2026, 3, 31); // 90 days

    test('rejects a Flow shorter than 7 days', () {
      expect(
        validateRevealDates(start, d(2026, 1, 6), [d(2026, 1, 6)]),
        RevealDatesProblem.flowTooShort,
      );
    });

    test('rejects no reveals', () {
      expect(validateRevealDates(start, end, []), RevealDatesProblem.empty);
    });

    test('rejects a last reveal that is not the end date', () {
      expect(
        validateRevealDates(start, end, [d(2026, 2, 1), d(2026, 3, 20)]),
        RevealDatesProblem.lastIsNotEndDate,
      );
    });

    test('rejects reveals closer than 2 weeks apart', () {
      expect(
        validateRevealDates(start, end, [d(2026, 2, 1), d(2026, 2, 10), end]),
        RevealDatesProblem.tooClose,
      );
    });

    test('rejects a first reveal less than 2 weeks after the start', () {
      expect(
        validateRevealDates(start, end, [d(2026, 1, 10), end]),
        RevealDatesProblem.tooClose,
      );
    });

    test('rejects out-of-order or duplicate dates', () {
      expect(
        validateRevealDates(start, end, [d(2026, 2, 15), d(2026, 2, 1), end]),
        RevealDatesProblem.notSorted,
      );
    });

    test('rejects a reveal before the start', () {
      expect(
        validateRevealDates(start, end, [d(2025, 12, 1), end]),
        RevealDatesProblem.outsideFlow,
      );
    });

    test('rejects more reveals than the Flow allows', () {
      final short = endFor(20); // max 1
      expect(
        validateRevealDates(start, short, [d(2026, 1, 15), short]),
        RevealDatesProblem.tooMany,
      );
    });

    test('accepts user-adjusted dates that keep the 2-week gap', () {
      expect(
        validateRevealDates(start, end, [d(2026, 1, 20), d(2026, 2, 28), end]),
        isNull,
      );
    });

    test('a short Flow with only its end date is valid', () {
      expect(validateRevealDates(start, endFor(9), [endFor(9)]), isNull);
    });
  });

  group('unlockDateForCapture', () {
    final reveals = [d(2026, 1, 30), d(2026, 3, 1), d(2026, 3, 31)];
    final end = d(2026, 3, 31);

    test('unlocks on the first reveal after the capture day', () {
      expect(
        unlockDateForCapture(
          captured: DateTime(2026, 1, 12, 8, 30),
          reveals: reveals,
          end: end,
        ),
        d(2026, 1, 30),
      );
    });

    test('a photo taken on a reveal day waits for the next reveal', () {
      expect(
        unlockDateForCapture(
          captured: DateTime(2026, 1, 30, 9),
          reveals: reveals,
          end: end,
        ),
        d(2026, 3, 1),
      );
    });

    test('a photo taken on the end date unlocks the day after it', () {
      expect(
        unlockDateForCapture(
          captured: DateTime(2026, 3, 31, 9),
          reveals: reveals,
          end: end,
        ),
        d(2026, 4, 1),
      );
    });
  });

  test('dayKey round-trips', () {
    expect(dayKey(d(2026, 11, 4)), 20261104);
    expect(dayFromKey(20261104), d(2026, 11, 4));
  });

  group('revealsAfterExtendingEnd', () {
    final reveals = [d(2026, 1, 30), d(2026, 3, 1), d(2026, 3, 31)];

    test(
      'keeps the old end as a reveal when the new end is 2+ weeks later',
      () {
        final updated = revealsAfterExtendingEnd(
          reveals: reveals,
          oldEnd: d(2026, 3, 31),
          newEnd: d(2026, 4, 30),
        );
        expect(updated, [...reveals, d(2026, 4, 30)]);
        expect(
          validateRevealDates(d(2026, 1, 1), d(2026, 4, 30), updated),
          isNull,
        );
      },
    );

    test('replaces the old end when the new end is under 2 weeks later', () {
      final updated = revealsAfterExtendingEnd(
        reveals: reveals,
        oldEnd: d(2026, 3, 31),
        newEnd: d(2026, 4, 5),
      );
      expect(updated, [d(2026, 1, 30), d(2026, 3, 1), d(2026, 4, 5)]);
      expect(
        validateRevealDates(d(2026, 1, 1), d(2026, 4, 5), updated),
        isNull,
      );
    });
  });

  test('revealsWithAdded inserts in date order', () {
    expect(revealsWithAdded([d(2026, 1, 30), d(2026, 3, 31)], d(2026, 3, 1)), [
      d(2026, 1, 30),
      d(2026, 3, 1),
      d(2026, 3, 31),
    ]);
  });
}
