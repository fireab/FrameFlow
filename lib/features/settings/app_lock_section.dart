import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/stepper_row.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import '../lock/pin_setup_screen.dart';
import 'expandable_setting_row.dart';

/// Whether App Lock is on isn't in `AppState`/ObjectBox at all — it's
/// derived from whether a PIN hash exists in `SecureKeyStore`, so this
/// widget owns its own small bit of loaded-async-state rather than
/// reading it reactively like the other settings rows.
class AppLockSection extends ConsumerStatefulWidget {
  const AppLockSection({super.key});

  @override
  ConsumerState<AppLockSection> createState() => _AppLockSectionState();
}

class _AppLockSectionState extends ConsumerState<AppLockSection> {
  bool? _hasPinSet;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final hasPinSet = await ref.read(appNotifierProvider.notifier).hasPinSet();
    if (mounted) setState(() => _hasPinSet = hasPinSet);
  }

  Future<void> _openPinSetup() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PinSetupScreen()));
    await _refresh();
  }

  Future<void> _turnOff() async {
    await ref.read(appNotifierProvider.notifier).disableAppLock();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    final hasPinSet = _hasPinSet;

    if (hasPinSet == null) {
      // Still loading the one time this reads from secure storage —
      // avoid a layout jump by reserving the row's usual height.
      return const SizedBox(height: 48);
    }

    final summary = hasPinSet
        ? 'On · ${state.appLockGracePeriodMinutes}m grace'
        : 'Off';

    return ExpandableSettingRow(
      title: 'App Lock',
      summary: summary,
      expanded: state.settingsExpanded == SettingsSection.appLock,
      onTap: notifier.toggleAppLockExpand,
      child: hasPinSet ? _buildEnabledContent() : _buildDisabledContent(),
    );
  }

  Widget _buildDisabledContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Require a PIN to open FrameFlow after it\'s been backgrounded — separate from your Recovery Code, so forgetting it never risks your photos.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            color: AppColors.inkFaint,
            height: 1.5,
          ),
        ),
        const SizedBox(height: AppSpacing.lg2),
        PrimaryButton(label: 'Turn on App Lock', onPressed: _openPinSetup),
      ],
    );
  }

  Widget _buildEnabledContent() {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('LOCK AFTER', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.md),
        StepperRow(
          labelBuilder: (v) =>
              '$v minute${v == 1 ? '' : 's'} in the background',
          value: state.appLockGracePeriodMinutes,
          onDecrement: notifier.decAppLockGracePeriod,
          onIncrement: notifier.incAppLockGracePeriod,
        ),
        const SizedBox(height: AppSpacing.lg2),
        GestureDetector(
          onTap: _openPinSetup,
          child: const Text(
            'Change PIN',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.accent,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GestureDetector(
          onTap: _turnOff,
          child: const Text(
            'Turn off App Lock',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.danger,
            ),
          ),
        ),
      ],
    );
  }
}
