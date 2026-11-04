import 'package:objectbox/objectbox.dart';

/// One auditable row per logged workout — the source of truth for the
/// milestone lock rule (SRS FR-2.3). Deliberately a history, not a mutable
/// counter: the current count is always `box.count()`, never a field that
/// could drift out of sync with reality.
@Entity()
class WorkoutLogEntity {
  @Id()
  int id;

  @Property(type: PropertyType.date)
  DateTime loggedAt;

  /// Always 'manualCheckIn' today (the resolved scope decision keeps this
  /// as a manual affordance only), kept as a field so a future event
  /// source (e.g. a notification action) can be added without a migration.
  String source;

  /// The Flow this check-in counts toward. 0 only for a check-in from
  /// before Flows existed, until `LegacyPlanMigration` assigns it.
  @Index()
  int flowId;

  WorkoutLogEntity({
    this.id = 0,
    required this.loggedAt,
    this.source = 'manualCheckIn',
    this.flowId = 0,
  });
}
