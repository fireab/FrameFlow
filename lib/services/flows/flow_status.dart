import '../storage/entities/flow_entity.dart';
import 'reveal_dates.dart';

/// Archived is not a status here — it's `FlowEntity.isArchived`, a
/// separate flag on top of a Completed or Stopped Flow.
enum FlowStatus { upcoming, active, completed, stopped }

/// A Flow is Active from its start date *through* its end date and
/// Completed from the day after — never earlier, since Completed means the
/// plan ran its full length. Stopping early is the only way out before
/// that, and wins over the dates. A converted pre-Flows plan with no end
/// date yet stays Active until one is set.
FlowStatus flowStatusOn(FlowEntity flow, DateTime today) {
  if (flow.stoppedAt != null) return FlowStatus.stopped;
  if (daysBetween(today, flow.startDate) > 0) return FlowStatus.upcoming;
  final end = flow.endDate;
  if (end != null && daysBetween(end, today) > 0) return FlowStatus.completed;
  return FlowStatus.active;
}

/// Active or Upcoming — the Flow that blocks starting another one.
bool isCurrentFlow(FlowEntity flow, DateTime today) {
  final status = flowStatusOn(flow, today);
  return status == FlowStatus.active || status == FlowStatus.upcoming;
}
