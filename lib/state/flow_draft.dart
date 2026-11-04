import '../services/flows/reveal_dates.dart';
import '../services/storage/entities/flow_entity.dart';

/// Most photo days a Flow may have per week — same cap the old single plan
/// used, so photos stay a weekly ritual rather than a daily chore.
const int maxPhotoWeekdaysPerFlow = 3;

/// The editable state behind the create-a-Flow wizard. Plain and mutable
/// on purpose: it lives inside the wizard's own `State`, and only becomes
/// a [FlowEntity] once the user finishes.
class FlowDraft {
  String name;
  String purpose;
  String expectedResult;
  DateTime start;
  DateTime end;
  List<DateTime> reveals;
  List<bool> gymWeekdays;
  int gymTimeMinutesOfDay;
  List<bool> photoWeekdays;
  int photoTimeMinutesOfDay;
  int maxPhotosPerDay;

  FlowDraft({
    this.name = '',
    this.purpose = '',
    this.expectedResult = '',
    required this.start,
    required this.end,
    required this.reveals,
    List<bool>? gymWeekdays,
    this.gymTimeMinutesOfDay = 17 * 60,
    List<bool>? photoWeekdays,
    this.photoTimeMinutesOfDay = 8 * 60,
    this.maxPhotosPerDay = 1,
  }) : gymWeekdays = gymWeekdays ?? List.filled(7, false),
       photoWeekdays = photoWeekdays ?? _sundayOnly();

  /// A new Flow starting today and running 90 days, with three reveals
  /// spread over it — a sensible starting point the user then adjusts.
  factory FlowDraft.startingToday() {
    final today = dateOnly(DateTime.now());
    final end = addDays(today, 89);
    return FlowDraft(
      start: today,
      end: end,
      reveals: spreadRevealDates(today, end, 3),
    );
  }

  static List<bool> _sundayOnly() => [true, ...List.filled(6, false)];

  bool get hasAbout => name.trim().isNotEmpty && purpose.trim().isNotEmpty;

  bool get hasPhotoDay => photoWeekdays.contains(true);

  FlowEntity toEntity() => FlowEntity(
    name: name.trim(),
    purpose: purpose.trim(),
    expectedResult: expectedResult.trim().isEmpty
        ? null
        : expectedResult.trim(),
    startDate: dateOnly(start),
    endDate: dateOnly(end),
    revealDayKeys: reveals.map(dayKey).toList(),
    gymWeekdaysMask: _mask(gymWeekdays),
    gymTimeMinutesOfDay: gymTimeMinutesOfDay,
    photoWeekdaysMask: _mask(photoWeekdays),
    photoTimeMinutesOfDay: photoTimeMinutesOfDay,
    maxPhotosPerDay: maxPhotosPerDay,
    createdAt: DateTime.now(),
  );
}

int _mask(List<bool> days) {
  var mask = 0;
  for (var i = 0; i < days.length; i++) {
    if (days[i]) mask |= 1 << i;
  }
  return mask;
}
