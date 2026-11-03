import 'package:objectbox/objectbox.dart';

/// Singleton row — the box holds at most one [SettingsEntity], whatever
/// id ObjectBox happens to assign it on first insert (see
/// `SettingsRepository`, which never hardcodes an id: ObjectBox rejects
/// an explicit non-zero id on a box's very first insert, since that id
/// hasn't been claimed by its own auto-increment sequence yet). The bot
/// token, chat id, and AES key are deliberately absent from this entity —
/// those live only in `SecureKeyStore` per SRS FR-1.5.
@Entity()
class SettingsEntity {
  @Id()
  int id;

  String profileName;

  /// Bitmask over the 7 weekdays (bit 0 = Sunday .. bit 6 = Saturday,
  /// matching the prototype's weekDays array order) — simpler and more
  /// portable than a stored list for a fixed 7-day set.
  int gymWeekdaysMask;
  int gymTimeMinutesOfDay;

  /// Same bitmask encoding as [gymWeekdaysMask] — up to 3 days may be
  /// selected (enforced in the UI layer via `AppNotifier.togglePhotoWeekday`),
  /// zero is a valid "nothing configured yet" state.
  int photoWeekdaysMask;
  int photoTimeMinutesOfDay;

  /// Caps how many progress photos [CaptureFlowService] will accept in a
  /// single calendar day — not an SRS requirement, added on request to
  /// stop accidental multi-capture bursts from diluting the timeline.
  int maxPhotosPerDay;

  /// 'fixedDuration' | 'fixedDate' | 'milestone'
  String lockRuleType;
  int? lockRuleFixedDurationDays;
  int? lockRuleFixedDayOfMonthPresetIndex; // index into the 1st/15th/last-day presets
  int? lockRuleMilestoneThreshold;

  bool isOnboarded;

  /// Atomic counter for unlock-alert notification ids, starting clear of
  /// the fixed gym (1..7) / photo (2000) bands.
  int nextNotificationId;

  int? lastBackupMessageId;

  @Property(type: PropertyType.date)
  DateTime? lastBackupAt;

  /// Device-local bookkeeping for the app-open/resume catch-up check
  /// (`AppLifecycleSyncTrigger`) — some Android OEMs (observed on Samsung
  /// OneUI) silently drop the scheduled-alarm broadcast that's supposed to
  /// show gym/photo reminders even though the alarm itself fires exactly
  /// on time. These track the last calendar day each reminder was
  /// surfaced (by the real alarm OR this catch-up) so a reminder whose
  /// time has already passed today gets shown immediately next time the
  /// app is opened, without re-showing it every subsequent resume that
  /// same day. Deliberately absent from `SettingsBackupItem` — this is
  /// per-device state, not user configuration.
  @Property(type: PropertyType.date)
  DateTime? lastGymCatchUpAt;

  @Property(type: PropertyType.date)
  DateTime? lastPhotoCatchUpAt;

  /// When onboarding finished — the Activity calendar uses this to skip
  /// dates before the app was ever tracking, instead of showing them as
  /// "missed" for a schedule the user hadn't configured yet.
  @Property(type: PropertyType.date)
  DateTime? trackingStartedAt;

  /// How long the app can sit backgrounded before the next resume requires
  /// the app-lock PIN again. Whether app-lock is enabled at all is *not*
  /// tracked here — it's derived from whether a PIN hash exists in
  /// `SecureKeyStore`, so there's nothing here that can drift out of sync
  /// with the actual lock state.
  int appLockGracePeriodMinutes;

  /// 'kg' | 'lb' — the unit new weight entries are logged in and the
  /// weight tracker's chart/list display in. Existing entries keep
  /// whatever unit they were actually entered in; this only controls
  /// what they're converted to for display.
  String weightUnit;

  /// Camera self-timer delay in seconds — 0 means off, otherwise 1..10.
  /// Remembers the last choice so the camera reopens with it. Deliberately
  /// absent from `SettingsBackupItem`: a per-device convenience, not user
  /// configuration worth restoring after a reinstall.
  int cameraTimerSeconds;

  SettingsEntity({
    this.id = 0,
    this.profileName = '',
    this.gymWeekdaysMask = 0,
    this.gymTimeMinutesOfDay = 17 * 60,
    this.photoWeekdaysMask = 1, // Sunday, matching the old single-day default
    this.photoTimeMinutesOfDay = 8 * 60,
    this.maxPhotosPerDay = 1,
    this.lockRuleType = 'fixedDuration',
    this.lockRuleFixedDurationDays = 30,
    this.lockRuleFixedDayOfMonthPresetIndex = 0,
    this.lockRuleMilestoneThreshold = 12,
    this.isOnboarded = false,
    this.nextNotificationId = 10000,
    this.lastBackupMessageId,
    this.lastBackupAt,
    this.lastGymCatchUpAt,
    this.lastPhotoCatchUpAt,
    this.trackingStartedAt,
    this.appLockGracePeriodMinutes = 2,
    this.weightUnit = 'kg',
    this.cameraTimerSeconds = 0,
  });

  List<bool> get gymWeekdays =>
      List.generate(7, (i) => (gymWeekdaysMask >> i) & 1 == 1);

  void setGymWeekday(int index, bool value) {
    if (value) {
      gymWeekdaysMask |= (1 << index);
    } else {
      gymWeekdaysMask &= ~(1 << index);
    }
  }

  List<bool> get photoWeekdays =>
      List.generate(7, (i) => (photoWeekdaysMask >> i) & 1 == 1);

  void setPhotoWeekday(int index, bool value) {
    if (value) {
      photoWeekdaysMask |= (1 << index);
    } else {
      photoWeekdaysMask &= ~(1 << index);
    }
  }
}
