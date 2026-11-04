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
