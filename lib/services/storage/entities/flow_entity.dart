import 'package:objectbox/objectbox.dart';

/// One plan ("Flow"): its goal, its date range, when its photos get
/// revealed, and the gym/photo rhythm it runs on. Only one Flow is Active
/// or Upcoming at a time; finished ones stay as history.
///
/// Status (Upcoming / Active / Completed / Stopped) is deliberately not
/// stored — it's derived from the dates plus [stoppedAt] by
/// `flowStatusOn()` (`lib/services/flows/flow_status.dart`), so a Flow
/// becomes Completed on its end date even if the app is never opened,
/// without a background job having to flip a field.
@Entity()
class FlowEntity {
  @Id()
  int id;

  String name;
  String purpose;

  /// Optional — what the user hopes to see by the end date.
  String? expectedResult;

  /// Local midnight of the first day.
  @Property(type: PropertyType.date)
  DateTime startDate;

  /// Local midnight of the last day — the Flow is active *through* this
  /// day. Null only for a Flow converted from the pre-Flows single plan,
  /// until the user picks an end date for it.
  @Property(type: PropertyType.date)
  DateTime? endDate;

  /// Reveal days as `yyyymmdd` keys (see `reveal_dates.dart`), sorted, the
  /// last one always equal to [endDate]. Stored as plain day keys rather
  /// than timestamps so a reveal day can never shift across a DST or
  /// time-zone change.
  @Property(type: PropertyType.intVector)
  List<int> revealDayKeys;

  /// Same bitmask encoding as `SettingsEntity.gymWeekdaysMask`
  /// (bit 0 = Sunday .. bit 6 = Saturday).
  int gymWeekdaysMask;
  int gymTimeMinutesOfDay;
  int photoWeekdaysMask;
  int photoTimeMinutesOfDay;
  int maxPhotosPerDay;

  /// Set when the user stops the Flow before its end date. A stop always
  /// carries a reason — the UI won't allow one without it.
  @Property(type: PropertyType.date)
  DateTime? stoppedAt;
  String? stopReason;

  /// Archiving is separate from status: a Completed or Stopped Flow can be
  /// archived (and unarchived) without changing what happened to it.
  @Property(type: PropertyType.date)
  DateTime? archivedAt;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  FlowEntity({
    this.id = 0,
    required this.name,
    this.purpose = '',
    this.expectedResult,
    required this.startDate,
    this.endDate,
    List<int>? revealDayKeys,
    this.gymWeekdaysMask = 0,
    this.gymTimeMinutesOfDay = 17 * 60,
    this.photoWeekdaysMask = 1,
    this.photoTimeMinutesOfDay = 8 * 60,
    this.maxPhotosPerDay = 1,
    this.stoppedAt,
    this.stopReason,
    this.archivedAt,
    required this.createdAt,
  }) : revealDayKeys = revealDayKeys ?? [];

  bool get isArchived => archivedAt != null;

  /// True once the Flow has an end date and reveal dates — i.e. it was
  /// created as a Flow. A plan converted from before Flows existed has
  /// neither until the user sets them, and keeps the old lock rule
  /// meanwhile.
  bool get usesRevealDates => endDate != null && revealDayKeys.isNotEmpty;

  /// 0=Sunday..6=Saturday, same convention as `SettingsEntity`.
  List<bool> get gymWeekdays =>
      List.generate(7, (i) => (gymWeekdaysMask >> i) & 1 == 1);

  List<bool> get photoWeekdays =>
      List.generate(7, (i) => (photoWeekdaysMask >> i) & 1 == 1);
}
