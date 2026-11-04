/// Pure date rules for a Flow's reveal dates — no ObjectBox, no clock, so
/// every rule here is unit-testable in isolation.
///
/// A Flow's days (start..end, inclusive) are split into consecutive
/// *periods*, each ending on a reveal date; the end date always closes the
/// last one. A period is at least [revealPeriodDays] long, which is what
/// caps how many reveals a Flow may have (1 per 2 weeks) and keeps
/// reveals from piling up day after day.
library;

/// Minimum days per reveal period — 1 reveal per 2 weeks of Flow length.
const int revealPeriodDays = 14;

/// Shortest allowed Flow, start and end day included.
const int minFlowLengthDays = 7;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [a] to [b], computed on UTC dates so a DST
/// change in between can't turn a day into 23 or 25 hours.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// `yyyymmdd` storage key for a calendar day (e.g. 2026-11-04 → 20261104).
int dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

DateTime dayFromKey(int key) =>
    DateTime(key ~/ 10000, (key ~/ 100) % 100, key % 100);

/// Number of days in the Flow, start and end day both counted.
int flowLengthDays(DateTime start, DateTime end) => daysBetween(start, end) + 1;

/// How many reveal dates a Flow of this range may have: 1 per
/// [revealPeriodDays], never fewer than 1 (the end date itself).
int maxRevealCount(DateTime start, DateTime end) {
  final perPeriod = flowLengthDays(start, end) ~/ revealPeriodDays;
  return perPeriod < 1 ? 1 : perPeriod;
}

/// [count] reveal dates spread as evenly as possible over the Flow, the
/// last one always the end date. [count] is clamped to
/// `1..maxRevealCount`.
List<DateTime> spreadRevealDates(DateTime start, DateTime end, int count) {
  final max = maxRevealCount(start, end);
  final n = count.clamp(1, max);
  final length = flowLengthDays(start, end);
  final first = dateOnly(start);
  return [
    for (var i = 1; i <= n; i++) addDays(first, (length * i / n).round() - 1),
  ];
}

enum RevealDatesProblem {
  flowTooShort,
  empty,
  tooMany,
  notSorted,
  outsideFlow,
  lastIsNotEndDate,
  tooClose,
}

/// Null when [reveals] is a valid set for this Flow, otherwise the first
/// rule it breaks. Used when the user adjusts the auto-spread dates.
RevealDatesProblem? validateRevealDates(
  DateTime start,
  DateTime end,
  List<DateTime> reveals,
) {
  if (flowLengthDays(start, end) < minFlowLengthDays) {
    return RevealDatesProblem.flowTooShort;
  }
  if (reveals.isEmpty) return RevealDatesProblem.empty;
  if (reveals.length > maxRevealCount(start, end)) {
    return RevealDatesProblem.tooMany;
  }
  for (var i = 1; i < reveals.length; i++) {
    if (daysBetween(reveals[i - 1], reveals[i]) <= 0) {
      return RevealDatesProblem.notSorted;
    }
  }
  if (daysBetween(start, reveals.first) < 0 ||
      daysBetween(reveals.last, end) < 0) {
    return RevealDatesProblem.outsideFlow;
  }
  if (daysBetween(reveals.last, end) != 0) {
    return RevealDatesProblem.lastIsNotEndDate;
  }
  // A Flow short enough for only one reveal has just the end date, so
  // there's no period length to enforce.
  if (reveals.length > 1) {
    var periodStart = dateOnly(start);
    for (final reveal in reveals) {
      if (daysBetween(periodStart, reveal) + 1 < revealPeriodDays) {
        return RevealDatesProblem.tooClose;
      }
      periodStart = addDays(reveal, 1);
    }
  }
  return null;
}

/// When a photo captured on [captured] unlocks: midnight of the first
/// reveal date strictly after the capture day. A photo taken on a reveal
/// day waits for the next one; one taken on the end date (no reveal left)
/// unlocks when the Flow completes, the day after [end].
DateTime unlockDateForCapture({
  required DateTime captured,
  required List<DateTime> reveals,
  required DateTime end,
}) {
  for (final reveal in reveals) {
    if (daysBetween(captured, reveal) > 0) return dateOnly(reveal);
  }
  return addDays(end, 1);
}

/// Reveal dates after the end date moves from [oldEnd] to a later
/// [newEnd]. The old end date stays as a reveal when there are at least
/// [revealPeriodDays] between it and the new end; otherwise it's replaced
/// by the new end, so reveals never end up closer than the rules allow.
List<DateTime> revealsAfterExtendingEnd({
  required List<DateTime> reveals,
  required DateTime oldEnd,
  required DateTime newEnd,
}) {
  final kept = reveals.where((r) => daysBetween(r, oldEnd) > 0).toList();
  if (daysBetween(oldEnd, newEnd) >= revealPeriodDays) {
    kept.add(dateOnly(oldEnd));
  }
  return [...kept, dateOnly(newEnd)];
}

/// [reveals] with [day] added in date order.
List<DateTime> revealsWithAdded(List<DateTime> reveals, DateTime day) =>
    [...reveals, dateOnly(day)]..sort((a, b) => a.compareTo(b));
