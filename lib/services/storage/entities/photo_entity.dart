import 'package:objectbox/objectbox.dart';

/// SRS FR-4.5 / FR-5.* / FR-6.*: one row per captured progress photo,
/// tracking its local encrypted file, its Telegram-side reference once
/// uploaded, and when it's allowed to be viewed.
@Entity()
class PhotoEntity {
  @Id()
  int id;

  /// Path to the local `.bin` file. Set to null once FR-5.5 deletes it
  /// after a successful upload — from then on the only copy is Telegram's.
  String? localPath;

  String? remoteFileId;
  String? remoteFileUniqueId;
  int? remoteMessageId;

  @Property(type: PropertyType.date)
  DateTime capturedAt;

  /// Null for a still-locked milestone photo (the qualifying event hasn't
  /// happened yet, so there is no timestamp to compute). Fixed-duration and
  /// fixed-date photos get a real value immediately at capture time.
  @Property(type: PropertyType.date)
  DateTime? unlockDate;

  bool isUploaded;
  int uploadAttempts;

  @Property(type: PropertyType.date)
  DateTime? nextAttemptAt;

  String? lastError;

  /// Snapshot of the workout count at capture time — needed to evaluate
  /// the milestone rule (`workoutCountAtCapture + threshold <= current`)
  /// without depending on a mutable running counter.
  int workoutCountAtCapture;

  /// One of 'fixedDuration' | 'fixedDate' | 'milestone', frozen at capture
  /// time so a later settings edit never retroactively re-locks or
  /// unlocks an existing photo.
  String lockRuleTypeSnapshot;

  /// Milestone workout-count threshold at capture time (only meaningful
  /// when [lockRuleTypeSnapshot] is 'milestone'), frozen for the same
  /// reason as [lockRuleTypeSnapshot] itself.
  int? milestoneThresholdSnapshot;

  /// Pre-allocated id for this photo's unlock-alert notification (fixed
  /// duration/date types only; milestone unlocks fire immediately instead
  /// of being scheduled, so this id goes unused for those).
  int notificationId;

  /// The Flow this photo was taken in. 0 only for a photo from before
  /// Flows existed, until `LegacyPlanMigration` assigns it.
  @Index()
  int flowId;

  PhotoEntity({
    this.id = 0,
    this.localPath,
    this.remoteFileId,
    this.remoteFileUniqueId,
    this.remoteMessageId,
    required this.capturedAt,
    this.unlockDate,
    this.isUploaded = false,
    this.uploadAttempts = 0,
    this.nextAttemptAt,
    this.lastError,
    required this.workoutCountAtCapture,
    required this.lockRuleTypeSnapshot,
    this.milestoneThresholdSnapshot,
    required this.notificationId,
    this.flowId = 0,
  });

  bool get isLocked =>
      unlockDate == null || unlockDate!.isAfter(DateTime.now());
}
