import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/segmented_control.dart';
import '../../state/providers.dart';

/// Shows the add-weight bottom sheet. The date/time is never asked for —
/// it's always "now", the same auto-tracked-timestamp approach as the
/// workout check-in — so this is the only entry point into logging a
/// reading.
Future<void> showAddWeightSheet(BuildContext context, String initialUnit) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddWeightSheet(initialUnit: initialUnit),
  );
}

class _AddWeightSheet extends ConsumerStatefulWidget {
  final String initialUnit;
  const _AddWeightSheet({required this.initialUnit});

  @override
  ConsumerState<_AddWeightSheet> createState() => _AddWeightSheetState();
}

class _AddWeightSheetState extends ConsumerState<_AddWeightSheet> {
  late final TextEditingController _controller = TextEditingController();
  late String _unit = widget.initialUnit;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(_controller.text.trim());
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter a valid weight');
      return;
    }
    ref.read(appNotifierProvider.notifier).logWeight(value, _unit);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.screenH,
          AppSpacing.screenH,
          AppSpacing.xxl,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusXxl),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Log weight', style: AppTextStyles.stepTitle),
            const SizedBox(height: AppSpacing.screenGap),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.panel,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: TextField(
                controller: _controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: '0.0',
                  hintStyle: TextStyle(color: AppColors.inkFainter),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  color: AppColors.danger,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.base),
            AppSegmentedControl(
              labels: const ['kg', 'lb'],
              selectedIndex: _unit == 'kg' ? 0 : 1,
              onSelect: (i) => setState(() => _unit = i == 0 ? 'kg' : 'lb'),
            ),
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(label: 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
