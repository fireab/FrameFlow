import '../storage/entities/photo_entity.dart';
import '../storage/entities/settings_entity.dart';
import '../storage/entities/weight_entry_entity.dart';
import '../storage/entities/workout_log_entity.dart';

/// Everything FR-7.1 bundles into `backup.json` before encryption. Deliberately
/// excludes all three BYOT secrets (token/chat id/AES key) — those are
/// re-established through onboarding + the Recovery Code prompt on restore,
/// never round-tripped through the backup file itself.
class BackupPayload {
  final SettingsBackupItem settings;
  final List<PhotoBackupItem> photos;
  final List<WorkoutLogBackupItem> workoutLogs;
  final List<WeightEntryBackupItem> weightEntries;

  const BackupPayload({
    required this.settings,
    required this.photos,
    required this.workoutLogs,
    required this.weightEntries,
  });

  Map<String, dynamic> toJson() => {
    'formatVersion': 1,
    'settings': settings.toJson(),
    'photos': photos.map((p) => p.toJson()).toList(),
    'workoutLogs': workoutLogs.map((w) => w.toJson()).toList(),
    'weightEntries': weightEntries.map((w) => w.toJson()).toList(),
  };

  factory BackupPayload.fromJson(Map<String, dynamic> json) => BackupPayload(
    settings: SettingsBackupItem.fromJson(
      json['settings'] as Map<String, dynamic>,
    ),
    photos: (json['photos'] as List)
        .cast<Map<String, dynamic>>()
        .map(PhotoBackupItem.fromJson)
        .toList(),
    workoutLogs: (json['workoutLogs'] as List)
        .cast<Map<String, dynamic>>()
        .map(WorkoutLogBackupItem.fromJson)
        .toList(),
    // Absent entirely in backups written before this feature existed —
    // default to empty rather than throwing on an older pinned backup.
    weightEntries: (json['weightEntries'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(WeightEntryBackupItem.fromJson)
        .toList(),
  );
}

class SettingsBackupItem {
  final String profileName;
  final int gymWeekdaysMask;
  final int gymTimeMinutesOfDay;
  final int photoWeekdaysMask;
  final int photoTimeMinutesOfDay;
  final int maxPhotosPerDay;
  final String lockRuleType;
  final int? lockRuleFixedDurationDays;
  final int? lockRuleFixedDayOfMonthPresetIndex;
  final int? lockRuleMilestoneThreshold;
  final DateTime? trackingStartedAt;

  /// A non-secret preference, safe to back up like any other schedule
  /// setting — the app-lock PIN itself is deliberately never included
  /// anywhere in this payload (it lives only in this device's
  /// `SecureKeyStore`), so a restore on a new device always requires
  /// setting a fresh PIN there rather than inheriting the old one.
  final int appLockGracePeriodMinutes;

  /// 'kg' | 'lb' — see [SettingsEntity.weightUnit].
  final String weightUnit;

  const SettingsBackupItem({
    required this.profileName,
    required this.gymWeekdaysMask,
    required this.gymTimeMinutesOfDay,
    required this.photoWeekdaysMask,
    required this.photoTimeMinutesOfDay,
    required this.maxPhotosPerDay,
    required this.lockRuleType,
    this.lockRuleFixedDurationDays,
    this.lockRuleFixedDayOfMonthPresetIndex,
    this.lockRuleMilestoneThreshold,
    this.trackingStartedAt,
    this.appLockGracePeriodMinutes = 2,
    this.weightUnit = 'kg',
  });

  factory SettingsBackupItem.fromEntity(SettingsEntity e) => SettingsBackupItem(
    profileName: e.profileName,
    gymWeekdaysMask: e.gymWeekdaysMask,
    gymTimeMinutesOfDay: e.gymTimeMinutesOfDay,
    photoWeekdaysMask: e.photoWeekdaysMask,
    photoTimeMinutesOfDay: e.photoTimeMinutesOfDay,
    maxPhotosPerDay: e.maxPhotosPerDay,
    lockRuleType: e.lockRuleType,
    lockRuleFixedDurationDays: e.lockRuleFixedDurationDays,
    lockRuleFixedDayOfMonthPresetIndex: e.lockRuleFixedDayOfMonthPresetIndex,
    lockRuleMilestoneThreshold: e.lockRuleMilestoneThreshold,
    trackingStartedAt: e.trackingStartedAt,
    appLockGracePeriodMinutes: e.appLockGracePeriodMinutes,
    weightUnit: e.weightUnit,
  );

  SettingsEntity toEntity() => SettingsEntity(
    profileName: profileName,
    gymWeekdaysMask: gymWeekdaysMask,
    gymTimeMinutesOfDay: gymTimeMinutesOfDay,
    photoWeekdaysMask: photoWeekdaysMask,
    photoTimeMinutesOfDay: photoTimeMinutesOfDay,
    maxPhotosPerDay: maxPhotosPerDay,
    lockRuleType: lockRuleType,
    lockRuleFixedDurationDays: lockRuleFixedDurationDays,
    lockRuleFixedDayOfMonthPresetIndex: lockRuleFixedDayOfMonthPresetIndex,
    lockRuleMilestoneThreshold: lockRuleMilestoneThreshold,
    isOnboarded: true,
    trackingStartedAt: trackingStartedAt,
    appLockGracePeriodMinutes: appLockGracePeriodMinutes,
    weightUnit: weightUnit,
  );

  Map<String, dynamic> toJson() => {
    'profileName': profileName,
    'gymWeekdaysMask': gymWeekdaysMask,
    'gymTimeMinutesOfDay': gymTimeMinutesOfDay,
    'photoWeekdaysMask': photoWeekdaysMask,
    'photoTimeMinutesOfDay': photoTimeMinutesOfDay,
    'maxPhotosPerDay': maxPhotosPerDay,
    'lockRuleType': lockRuleType,
    'lockRuleFixedDurationDays': lockRuleFixedDurationDays,
    'lockRuleFixedDayOfMonthPresetIndex': lockRuleFixedDayOfMonthPresetIndex,
    'lockRuleMilestoneThreshold': lockRuleMilestoneThreshold,
    'trackingStartedAt': trackingStartedAt?.toIso8601String(),
    'appLockGracePeriodMinutes': appLockGracePeriodMinutes,
    'weightUnit': weightUnit,
  };

  factory SettingsBackupItem.fromJson(Map<String, dynamic> json) =>
      SettingsBackupItem(
        profileName: json['profileName'] as String,
        gymWeekdaysMask: json['gymWeekdaysMask'] as int,
        gymTimeMinutesOfDay: json['gymTimeMinutesOfDay'] as int,
        photoWeekdaysMask: json['photoWeekdaysMask'] as int? ?? 1,
        photoTimeMinutesOfDay: json['photoTimeMinutesOfDay'] as int,
        maxPhotosPerDay: json['maxPhotosPerDay'] as int? ?? 1,
        lockRuleType: json['lockRuleType'] as String,
        lockRuleFixedDurationDays: json['lockRuleFixedDurationDays'] as int?,
        lockRuleFixedDayOfMonthPresetIndex:
            json['lockRuleFixedDayOfMonthPresetIndex'] as int?,
        lockRuleMilestoneThreshold: json['lockRuleMilestoneThreshold'] as int?,
        trackingStartedAt: json['trackingStartedAt'] != null
            ? DateTime.parse(json['trackingStartedAt'] as String)
            : null,
        appLockGracePeriodMinutes:
            json['appLockGracePeriodMinutes'] as int? ?? 2,
        weightUnit: json['weightUnit'] as String? ?? 'kg',
      );
}

/// Deliberately excludes [PhotoEntity.localPath] — device-specific and
/// meaningless post-reinstall. Restored rows have `localPath == null`;
/// unlocked ones are fetched from Telegram on demand via [PhotoEntity.remoteFileId].
class PhotoBackupItem {
  final String? remoteFileId;
  final String? remoteFileUniqueId;
  final int? remoteMessageId;
  final DateTime capturedAt;
  final DateTime? unlockDate;
  final bool isUploaded;
  final int workoutCountAtCapture;
  final String lockRuleTypeSnapshot;
  final int? milestoneThresholdSnapshot;
  final int notificationId;

  const PhotoBackupItem({
    this.remoteFileId,
    this.remoteFileUniqueId,
    this.remoteMessageId,
    required this.capturedAt,
    this.unlockDate,
    required this.isUploaded,
    required this.workoutCountAtCapture,
    required this.lockRuleTypeSnapshot,
    this.milestoneThresholdSnapshot,
    required this.notificationId,
  });

  factory PhotoBackupItem.fromEntity(PhotoEntity e) => PhotoBackupItem(
    remoteFileId: e.remoteFileId,
    remoteFileUniqueId: e.remoteFileUniqueId,
    remoteMessageId: e.remoteMessageId,
    capturedAt: e.capturedAt,
    unlockDate: e.unlockDate,
    isUploaded: e.isUploaded,
    workoutCountAtCapture: e.workoutCountAtCapture,
    lockRuleTypeSnapshot: e.lockRuleTypeSnapshot,
    milestoneThresholdSnapshot: e.milestoneThresholdSnapshot,
    notificationId: e.notificationId,
  );

  PhotoEntity toEntity() => PhotoEntity(
    remoteFileId: remoteFileId,
    remoteFileUniqueId: remoteFileUniqueId,
    remoteMessageId: remoteMessageId,
    capturedAt: capturedAt,
    unlockDate: unlockDate,
    isUploaded: isUploaded,
    workoutCountAtCapture: workoutCountAtCapture,
    lockRuleTypeSnapshot: lockRuleTypeSnapshot,
    milestoneThresholdSnapshot: milestoneThresholdSnapshot,
    notificationId: notificationId,
  );

  Map<String, dynamic> toJson() => {
    'remoteFileId': remoteFileId,
    'remoteFileUniqueId': remoteFileUniqueId,
    'remoteMessageId': remoteMessageId,
    'capturedAt': capturedAt.toIso8601String(),
    'unlockDate': unlockDate?.toIso8601String(),
    'isUploaded': isUploaded,
    'workoutCountAtCapture': workoutCountAtCapture,
    'lockRuleTypeSnapshot': lockRuleTypeSnapshot,
    'milestoneThresholdSnapshot': milestoneThresholdSnapshot,
    'notificationId': notificationId,
  };

  factory PhotoBackupItem.fromJson(Map<String, dynamic> json) =>
      PhotoBackupItem(
        remoteFileId: json['remoteFileId'] as String?,
        remoteFileUniqueId: json['remoteFileUniqueId'] as String?,
        remoteMessageId: json['remoteMessageId'] as int?,
        capturedAt: DateTime.parse(json['capturedAt'] as String),
        unlockDate: json['unlockDate'] != null
            ? DateTime.parse(json['unlockDate'] as String)
            : null,
        isUploaded: json['isUploaded'] as bool,
        workoutCountAtCapture: json['workoutCountAtCapture'] as int,
        lockRuleTypeSnapshot: json['lockRuleTypeSnapshot'] as String,
        milestoneThresholdSnapshot: json['milestoneThresholdSnapshot'] as int?,
        notificationId: json['notificationId'] as int,
      );
}

class WorkoutLogBackupItem {
  final DateTime loggedAt;
  final String source;

  const WorkoutLogBackupItem({required this.loggedAt, required this.source});

  factory WorkoutLogBackupItem.fromEntity(WorkoutLogEntity e) =>
      WorkoutLogBackupItem(loggedAt: e.loggedAt, source: e.source);

  WorkoutLogEntity toEntity() =>
      WorkoutLogEntity(loggedAt: loggedAt, source: source);

  Map<String, dynamic> toJson() => {
    'loggedAt': loggedAt.toIso8601String(),
    'source': source,
  };

  factory WorkoutLogBackupItem.fromJson(Map<String, dynamic> json) =>
      WorkoutLogBackupItem(
        loggedAt: DateTime.parse(json['loggedAt'] as String),
        source: json['source'] as String,
      );
}

class WeightEntryBackupItem {
  final DateTime loggedAt;
  final double value;
  final String unit;

  const WeightEntryBackupItem({
    required this.loggedAt,
    required this.value,
    required this.unit,
  });

  factory WeightEntryBackupItem.fromEntity(WeightEntryEntity e) =>
      WeightEntryBackupItem(loggedAt: e.loggedAt, value: e.value, unit: e.unit);

  WeightEntryEntity toEntity() =>
      WeightEntryEntity(loggedAt: loggedAt, value: value, unit: unit);

  Map<String, dynamic> toJson() => {
    'loggedAt': loggedAt.toIso8601String(),
    'value': value,
    'unit': unit,
  };

  factory WeightEntryBackupItem.fromJson(Map<String, dynamic> json) =>
      WeightEntryBackupItem(
        loggedAt: DateTime.parse(json['loggedAt'] as String),
        value: (json['value'] as num).toDouble(),
        unit: json['unit'] as String,
      );
}
