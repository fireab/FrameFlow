import '../storage/entities/flow_entity.dart';
import '../storage/repositories/flow_repository.dart';
import '../storage/repositories/photo_repository.dart';
import 'flow_status.dart';
import 'reveal_dates.dart';

/// Thrown when stopping a Flow without saying why — a stop always carries
/// a reason.
class StopReasonRequiredException implements Exception {
  const StopReasonRequiredException();
}

/// Flow lifecycle changes that also touch the Flow's photos. Callers are
/// responsible for rescheduling notifications afterwards
/// (`NotificationService.rescheduleAllFromDb`), keeping this class free of
/// the notification plugin.
class FlowService {
  final FlowRepository _flowRepository;
  final PhotoRepository _photoRepository;

  FlowService({
    required FlowRepository flowRepository,
    required PhotoRepository photoRepository,
  }) : _flowRepository = flowRepository,
       _photoRepository = photoRepository;

  /// Ends [flow] before its end date. The reason is required, and every
  /// photo of the Flow that is still locked unlocks right now — a stopped
  /// Flow's later reveal dates will never come. Returns the notification
  /// ids of the photos it unlocked, so the caller can cancel any unlock
  /// alert still pending for them.
  Future<List<int>> stopFlow(FlowEntity flow, String reason) async {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) throw const StopReasonRequiredException();
    final now = DateTime.now();
    flow
      ..stoppedAt = now
      ..stopReason = trimmed;
    await _flowRepository.update(flow);
    final unlocked = <int>[];
    for (final photo in _photoRepository.getByFlow(flow.id)) {
      if (photo.isLocked) {
        photo.unlockDate = now;
        await _photoRepository.update(photo);
        unlocked.add(photo.notificationId);
      }
    }
    return unlocked;
  }

  /// Makes sure no photo of [flow] stays locked past the Flow's
  /// completion (the day after its end date) — e.g. a pre-Flows photo
  /// whose old rule would unlock later, or a milestone photo with no date
  /// at all. Call whenever a Flow's end date is set or changed.
  Future<void> capUnlocksAtCompletion(FlowEntity flow) async {
    final end = flow.endDate;
    if (end == null) return;
    final completion = addDays(end, 1);
    for (final photo in _photoRepository.getByFlow(flow.id)) {
      final unlock = photo.unlockDate;
      if (unlock == null || unlock.isAfter(completion)) {
        photo.unlockDate = completion;
        await _photoRepository.update(photo);
      }
    }
  }

  /// Only a finished (Completed or Stopped) Flow can be archived — an
  /// Active one has to be stopped first.
  Future<void> archive(FlowEntity flow) async {
    if (isCurrentFlow(flow, DateTime.now())) {
      throw StateError('Stop the Flow before archiving it.');
    }
    flow.archivedAt = DateTime.now();
    await _flowRepository.update(flow);
  }

  Future<void> unarchive(FlowEntity flow) async {
    flow.archivedAt = null;
    await _flowRepository.update(flow);
  }
}
