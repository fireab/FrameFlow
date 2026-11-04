import '../../services/flows/flow_status.dart';
import '../../services/flows/reveal_dates.dart';
import '../../services/storage/entities/flow_entity.dart';

/// Short, user-facing explanation for a reveal-date rule the user broke
/// while adjusting dates.
String revealProblemText(RevealDatesProblem problem) => switch (problem) {
  RevealDatesProblem.flowTooShort =>
    'A Flow needs to be at least $minFlowLengthDays days long.',
  RevealDatesProblem.empty => 'Pick at least one reveal date.',
  RevealDatesProblem.tooMany =>
    'That is more reveal dates than this Flow allows.',
  RevealDatesProblem.notSorted => 'Reveal dates must be in order, one per day.',
  RevealDatesProblem.outsideFlow =>
    'Reveal dates must fall between the start and end date.',
  RevealDatesProblem.lastIsNotEndDate =>
    'The last reveal is always the end date.',
  RevealDatesProblem.tooClose =>
    'Reveal dates need at least 2 weeks between them.',
};

String formatDay(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

String flowStatusLabel(FlowEntity flow, DateTime now) {
  final status = switch (flowStatusOn(flow, now)) {
    FlowStatus.upcoming => 'Upcoming',
    FlowStatus.active => 'Active',
    FlowStatus.completed => 'Completed',
    FlowStatus.stopped => 'Stopped',
  };
  return flow.isArchived ? '$status · Archived' : status;
}

/// "Day 12 of 90 · 78 days left", "Starts in 3 days", "Ended Mar 31, 2026"…
String flowProgressText(FlowEntity flow, DateTime now) {
  final end = flow.endDate;
  switch (flowStatusOn(flow, now)) {
    case FlowStatus.upcoming:
      final days = daysBetween(now, flow.startDate);
      return 'Starts in $days day${days == 1 ? '' : 's'}';
    case FlowStatus.active:
      final day = daysBetween(flow.startDate, now) + 1;
      if (end == null) return 'Day $day';
      final total = flowLengthDays(flow.startDate, end);
      final left = daysBetween(now, end);
      return 'Day $day of $total · '
          '${left == 0 ? 'last day' : '$left day${left == 1 ? '' : 's'} left'}';
    case FlowStatus.completed:
      return 'Ended ${formatDay(end!)}';
    case FlowStatus.stopped:
      return 'Stopped ${formatDay(flow.stoppedAt!)}';
  }
}

String flowDateRangeText(FlowEntity flow) {
  final end = flow.endDate;
  return end == null
      ? 'Since ${formatDay(flow.startDate)}'
      : '${formatDay(flow.startDate)} – ${formatDay(end)}';
}

/// Next reveal date still ahead (today included), or null.
DateTime? nextRevealDate(FlowEntity flow, DateTime now) {
  for (final key in flow.revealDayKeys) {
    final day = dayFromKey(key);
    if (daysBetween(now, day) >= 0) return day;
  }
  return null;
}
