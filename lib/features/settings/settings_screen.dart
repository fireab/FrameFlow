import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/schedule_summary.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import '../schedule/gym_schedule_editor.dart';
import '../schedule/lock_rule_editor.dart';
import '../schedule/photo_schedule_editor.dart';
import 'app_lock_section.dart';
import 'disconnect_section.dart';
import 'expandable_setting_row.dart';
import 'profile_row.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    final settingsAsync = ref.watch(settingsProvider);
    final lastBackupAt = settingsAsync.valueOrNull?.lastBackupAt;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Settings', style: AppTextStyles.screenTitle),
          const SizedBox(height: AppSpacing.screenH),
          const ProfileRow(),
          const _StaticRow(label: 'Telegram', value: 'Connected'),
          ExpandableSettingRow(
            title: 'Gym schedule',
            summary: gymSummary(state.gymWeekdays, state.gymTimeMinutesOfDay),
            expanded: state.settingsExpanded == SettingsSection.gym,
            onTap: notifier.toggleGymExpand,
            child: const GymScheduleEditor(),
          ),
          ExpandableSettingRow(
            title: 'Photo schedule',
            summary: photoSummary(
              state.photoWeekdays,
              state.photoTimeMinutesOfDay,
            ),
            expanded: state.settingsExpanded == SettingsSection.photo,
            onTap: notifier.togglePhotoExpand,
            child: const PhotoScheduleEditor(),
          ),
          ExpandableSettingRow(
            title: 'Time-lock rule',
            summary: lockSummary(
              lockRuleType: state.lockRuleType,
              lockDays: state.lockRuleFixedDurationDays,
              lockDatePresetIndex: state.lockRuleFixedDayOfMonthPresetIndex,
              lockMilestone: state.lockRuleMilestoneThreshold,
            ),
            expanded: state.settingsExpanded == SettingsSection.lock,
            onTap: notifier.toggleLockExpand,
            child: const LockRuleEditor(),
          ),
          _StaticRow(label: 'Backup', value: _backupSummary(lastBackupAt)),
          const AppLockSection(),
          const SizedBox(height: AppSpacing.xxl),
          const DisconnectSection(),
        ],
      ),
    );
  }

  String _backupSummary(DateTime? lastBackupAt) {
    if (lastBackupAt == null) return 'Not backed up yet';
    final minutes = DateTime.now().difference(lastBackupAt).inMinutes;
    if (minutes < 1) return 'Last synced just now · pinned';
    if (minutes < 60) return 'Last synced ${minutes}m ago · pinned';
    final hours = minutes ~/ 60;
    return 'Last synced ${hours}h ago · pinned';
  }
}

class _StaticRow extends StatelessWidget {
  final String label;
  final String value;
  const _StaticRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: AppColors.ink,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: AppColors.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}
