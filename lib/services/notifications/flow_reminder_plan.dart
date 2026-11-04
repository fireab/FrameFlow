import '../flows/reveal_dates.dart';

/// Which upcoming days get a one-shot reminder for a Flow that has an end
/// date: days on the given weekdays, from [today] (or the Flow's start, if
/// later) up to [horizonDays] ahead, never past [end]. Pure, so the
/// "reminders stop when the Flow ends" rule is unit-testable without the
/// notification plugin.
///
/// Each entry's `dayOffset` (days from [today]) doubles as its slot in the
/// notification id band, so a given day always reuses the same id.
List<({int dayOffset, DateTime day})> oneShotReminderDays({
  required List<bool> weekdays, // 0=Sunday..6=Saturday
  required DateTime start,
  required DateTime end,
  required DateTime today,
  required int horizonDays,
}) {
  final first = dateOnly(today);
  return [
    for (var offset = 0; offset <= horizonDays; offset++)
      if (_isReminderDay(addDays(first, offset), weekdays, start, end))
        (dayOffset: offset, day: addDays(first, offset)),
  ];
}

bool _isReminderDay(
  DateTime day,
  List<bool> weekdays,
  DateTime start,
  DateTime end,
) =>
    weekdays[day.weekday % 7] &&
    daysBetween(start, day) >= 0 &&
    daysBetween(day, end) >= 0;

/// Reveal dates of a Flow that are still ahead (today included), with
/// their index in the Flow's reveal list — the slot for their alert id.
List<({int index, DateTime day})> upcomingRevealDays({
  required List<DateTime> reveals,
  required DateTime today,
}) => [
  for (var i = 0; i < reveals.length; i++)
    if (daysBetween(today, reveals[i]) >= 0) (index: i, day: reveals[i]),
];
