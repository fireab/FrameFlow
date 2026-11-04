import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../state/providers.dart';
import '../flows/flow_labels.dart';
import '../flows/flows_list_screen.dart';
import 'app_lock_section.dart';
import 'disconnect_section.dart';
import 'profile_row.dart';
import 'sync_status_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currentFlowProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Settings', style: AppTextStyles.screenTitle),
          const SizedBox(height: AppSpacing.screenH),
          const ProfileRow(),
          const _StaticRow(label: 'Telegram', value: 'Connected'),
          // Schedules and reveal dates belong to a Flow now — edited on
          // its details screen rather than here.
          _StaticRow(
            label: 'Your Flows',
            value: current == null
                ? 'No active Flow'
                : '${current.name} · ${flowProgressText(current, DateTime.now())}',
            onTap: () => FlowsListScreen.open(context),
          ),
          const AppLockSection(),
          const SizedBox(height: AppSpacing.xxl),
          const DisconnectSection(),
          const SyncStatusSection(),
        ],
      ),
    );
  }
}

class _StaticRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _StaticRow({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final row = Container(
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
    return onTap == null
        ? row
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: row,
          );
  }
}
