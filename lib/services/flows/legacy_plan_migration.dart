import '../../features/timeline/activity_calendar_data.dart';
import '../storage/entities/flow_entity.dart';
import '../storage/repositories/flow_repository.dart';
import '../storage/repositories/photo_repository.dart';
import '../storage/repositories/settings_repository.dart';
import '../storage/repositories/workout_log_repository.dart';
import 'reveal_dates.dart';

/// Turns the pre-Flows single plan (schedule + lock rule in
/// `SettingsEntity`) into the user's first Flow, and ties every photo and
/// workout check-in that has no Flow yet to it.
///
/// Safe to run on every launch: it only creates a Flow when there is none,
/// and only re-tags rows still at `flowId == 0` — so an interrupted run
/// simply finishes on the next one. The converted Flow has no end date;
/// the user is asked for one (and its reveal dates) separately.
class LegacyPlanMigration {
  final FlowRepository _flowRepository;
  final SettingsRepository _settingsRepository;
  final PhotoRepository _photoRepository;
  final WorkoutLogRepository _workoutLogRepository;

  LegacyPlanMigration({
    required FlowRepository flowRepository,
    required SettingsRepository settingsRepository,
    required PhotoRepository photoRepository,
    required WorkoutLogRepository workoutLogRepository,
  }) : _flowRepository = flowRepository,
       _settingsRepository = settingsRepository,
       _photoRepository = photoRepository,
       _workoutLogRepository = workoutLogRepository;

  /// Call only once the user has finished onboarding (or restored) — a
  /// brand-new user creates their first Flow themselves.
  Future<void> run() async {
    final flowId = _flowRepository.count() == 0
        ? await _convertLegacyPlan()
        : _flowRepository.getAll().first.id;
    _photoRepository.assignUntaggedToFlow(flowId);
    _workoutLogRepository.assignUntaggedToFlow(flowId);
  }

  Future<int> _convertLegacyPlan() async {
    final settings = _settingsRepository.getOrCreate();
    final now = DateTime.now();
    // Same "where does history start" rule the activity calendar already
    // uses, so the converted Flow covers everything the user has logged.
    final start = resolveTrackingStart(
      trackingStartedAt: settings.trackingStartedAt,
      workoutDays: _workoutLogRepository.getAll().map((w) => w.loggedAt),
      photoDays: _photoRepository.getAll().map((p) => p.capturedAt),
      today: dateOnly(now),
    );
    final flow = FlowEntity(
      name: 'My first Flow',
      startDate: dateOnly(start),
      gymWeekdaysMask: settings.gymWeekdaysMask,
      gymTimeMinutesOfDay: settings.gymTimeMinutesOfDay,
      photoWeekdaysMask: settings.photoWeekdaysMask,
      photoTimeMinutesOfDay: settings.photoTimeMinutesOfDay,
      maxPhotosPerDay: settings.maxPhotosPerDay,
      createdAt: now,
    );
    return _flowRepository.insert(flow);
  }
}
