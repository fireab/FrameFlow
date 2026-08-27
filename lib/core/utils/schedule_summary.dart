const List<String> weekdayLabels = [
  'Sun',
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
];

const List<String> lockRuleLabels = [
  'Fixed duration',
  'Fixed date',
  'Milestone',
];

/// Given directly in the prototype source — 1st / 15th / Last day.
const List<String> lockDatePresetLabels = ['1st', '15th', 'Last day'];

String minutesToLabel(int minutesOfDay) {
  final hour24 = minutesOfDay ~/ 60;
  final minute = minutesOfDay % 60;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '${hour12.toString()}:${minute.toString().padLeft(2, '0')} $period';
}

String gymSummary(List<bool> gymWeekdays, int gymTimeMinutesOfDay) {
  final days = [
    for (var i = 0; i < gymWeekdays.length; i++)
      if (gymWeekdays[i]) weekdayLabels[i],
  ];
  final daysText = days.isEmpty ? 'None set' : days.join('/');
  return '$daysText · ${minutesToLabel(gymTimeMinutesOfDay)}';
}

String photoSummary(List<bool> photoWeekdays, int photoTimeMinutesOfDay) {
  final days = [
    for (var i = 0; i < photoWeekdays.length; i++)
      if (photoWeekdays[i]) weekdayLabels[i],
  ];
  final daysText = days.isEmpty ? 'None set' : days.join('/');
  return '$daysText · ${minutesToLabel(photoTimeMinutesOfDay)}';
}

String lockSummary({
  required String lockRuleType,
  required int lockDays,
  required int lockDatePresetIndex,
  required int lockMilestone,
}) {
  switch (lockRuleType) {
    case 'fixedDuration':
      return '$lockDays days after capture';
    case 'fixedDate':
      return 'On the ${lockDatePresetLabels[lockDatePresetIndex]} of the month';
    case 'milestone':
      return 'After $lockMilestone workouts';
    default:
      return '';
  }
}
