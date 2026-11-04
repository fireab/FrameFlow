import '../storage/entities/flow_entity.dart';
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

  /// Empty in a version-1 backup (taken before Flows existed); restore
  /// then converts the plan in [settings] into a first Flow.
  final List<FlowBackupItem> flows;
  final List<PhotoBackupItem> photos;
  final List<WorkoutLogBackupItem> workoutLogs;
  final List<WeightEntryBackupItem> weightEntries;

  const BackupPayload({
    required this.settings,
    this.flows = const [],
    required this.photos,
    required this.workoutLogs,
    required this.weightEntries,
  });

  Map<String, dynamic> toJson() => {
    // 2 = adds Flows, plus `flowId` on photos and workout check-ins.
    'formatVersion': 2,
    'settings': settings.toJson(),
    'flows': flows.map((f) => f.toJson()).toList(),
    'photos': photos.map((p) => p.toJson()).toList(),
    'workoutLogs': workoutLogs.map((w) => w.toJson()).toList(),
    'weightEntries': weightEntries.map((w) => w.toJson()).toList(),
  };

  factory BackupPayload.fromJson(Map<String, dynamic> json) => BackupPayload(
    settings: SettingsBackupItem.fromJson(
      json['settings'] as Map<String, dynamic>,
    ),
    flows: (json['flows'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(FlowBackupItem.fromJson)
        .toList(),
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

  /// [FlowBackupItem.id] of the photo's Flow; 0 in a version-1 backup.
  final int flowId;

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
    this.flowId = 0,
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
    flowId: e.flowId,
  );

  /// [flowIdMap] maps backed-up Flow ids to the ids the restored Flows got
  /// on this device.
  PhotoEntity toEntity([Map<int, int> flowIdMap = const {}]) => PhotoEntity(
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
    flowId: flowIdMap[flowId] ?? 0,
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
    'flowId': flowId,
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
        flowId: json['flowId'] as int? ?? 0,
      );
}

class WorkoutLogBackupItem {
  final DateTime loggedAt;
  final String source;

  /// [FlowBackupItem.id] of the check-in's Flow; 0 in a version-1 backup.
  final int flowId;

  const WorkoutLogBackupItem({
    required this.loggedAt,
    required this.source,
    this.flowId = 0,
  });

  factory WorkoutLogBackupItem.fromEntity(WorkoutLogEntity e) =>
      WorkoutLogBackupItem(
        loggedAt: e.loggedAt,
        source: e.source,
        flowId: e.flowId,
      );

  /// See [PhotoBackupItem.toEntity] for [flowIdMap].
  WorkoutLogEntity toEntity([Map<int, int> flowIdMap = const {}]) =>
      WorkoutLogEntity(
        loggedAt: loggedAt,
        source: source,
        flowId: flowIdMap[flowId] ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'loggedAt': loggedAt.toIso8601String(),
    'source': source,
    'flowId': flowId,
  };

  factory WorkoutLogBackupItem.fromJson(Map<String, dynamic> json) =>
      WorkoutLogBackupItem(
        loggedAt: DateTime.parse(json['loggedAt'] as String),
        source: json['source'] as String,
        flowId: json['flowId'] as int? ?? 0,
      );
}

/// One Flow. [id] is its id on the device that took the backup — only
/// used to re-link photos and check-ins on restore, where the Flow gets a
/// fresh id of its own.
class FlowBackupItem {
  final int id;
  final String name;
  final String purpose;
  final String? expectedResult;
  final DateTime startDate;
  final DateTime? endDate;
  final List<int> revealDayKeys;
  final int gymWeekdaysMask;
  final int gymTimeMinutesOfDay;
  final int photoWeekdaysMask;
  final int photoTimeMinutesOfDay;
  final int maxPhotosPerDay;
  final DateTime? stoppedAt;
  final String? stopReason;
  final DateTime? archivedAt;
  final DateTime createdAt;

  const FlowBackupItem({
    required this.id,
    required this.name,
    required this.purpose,
    this.expectedResult,
    required this.startDate,
    this.endDate,
    required this.revealDayKeys,
    required this.gymWeekdaysMask,
    required this.gymTimeMinutesOfDay,
    required this.photoWeekdaysMask,
    required this.photoTimeMinutesOfDay,
    required this.maxPhotosPerDay,
    this.stoppedAt,
    this.stopReason,
    this.archivedAt,
    required this.createdAt,
  });

  factory FlowBackupItem.fromEntity(FlowEntity e) => FlowBackupItem(
    id: e.id,
    name: e.name,
    purpose: e.purpose,
    expectedResult: e.expectedResult,
    startDate: e.startDate,
    endDate: e.endDate,
    revealDayKeys: List.of(e.revealDayKeys),
    gymWeekdaysMask: e.gymWeekdaysMask,
    gymTimeMinutesOfDay: e.gymTimeMinutesOfDay,
    photoWeekdaysMask: e.photoWeekdaysMask,
    photoTimeMinutesOfDay: e.photoTimeMinutesOfDay,
    maxPhotosPerDay: e.maxPhotosPerDay,
    stoppedAt: e.stoppedAt,
    stopReason: e.stopReason,
    archivedAt: e.archivedAt,
    createdAt: e.createdAt,
  );

  /// A new row (id 0) — ObjectBox assigns the restored Flow its own id.
  FlowEntity toEntity() => FlowEntity(
    name: name,
    purpose: purpose,
    expectedResult: expectedResult,
    startDate: startDate,
    endDate: endDate,
    revealDayKeys: List.of(revealDayKeys),
    gymWeekdaysMask: gymWeekdaysMask,
    gymTimeMinutesOfDay: gymTimeMinutesOfDay,
    photoWeekdaysMask: photoWeekdaysMask,
    photoTimeMinutesOfDay: photoTimeMinutesOfDay,
    maxPhotosPerDay: maxPhotosPerDay,
    stoppedAt: stoppedAt,
    stopReason: stopReason,
    archivedAt: archivedAt,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'purpose': purpose,
    'expectedResult': expectedResult,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'revealDayKeys': revealDayKeys,
    'gymWeekdaysMask': gymWeekdaysMask,
    'gymTimeMinutesOfDay': gymTimeMinutesOfDay,
    'photoWeekdaysMask': photoWeekdaysMask,
    'photoTimeMinutesOfDay': photoTimeMinutesOfDay,
    'maxPhotosPerDay': maxPhotosPerDay,
    'stoppedAt': stoppedAt?.toIso8601String(),
    'stopReason': stopReason,
    'archivedAt': archivedAt?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
  };

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.parse(v as String);

  factory FlowBackupItem.fromJson(Map<String, dynamic> json) => FlowBackupItem(
    id: json['id'] as int,
    name: json['name'] as String,
    purpose: json['purpose'] as String? ?? '',
    expectedResult: json['expectedResult'] as String?,
    startDate: DateTime.parse(json['startDate'] as String),
    endDate: _date(json['endDate']),
    revealDayKeys: (json['revealDayKeys'] as List? ?? const []).cast<int>(),
    gymWeekdaysMask: json['gymWeekdaysMask'] as int,
    gymTimeMinutesOfDay: json['gymTimeMinutesOfDay'] as int,
    photoWeekdaysMask: json['photoWeekdaysMask'] as int,
    photoTimeMinutesOfDay: json['photoTimeMinutesOfDay'] as int,
    maxPhotosPerDay: json['maxPhotosPerDay'] as int? ?? 1,
    stoppedAt: _date(json['stoppedAt']),
    stopReason: json['stopReason'] as String?,
    archivedAt: _date(json['archivedAt']),
    createdAt: DateTime.parse(json['createdAt'] as String),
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
