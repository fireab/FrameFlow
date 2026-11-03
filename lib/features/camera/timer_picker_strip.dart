import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';

/// Self-timer options shown when the camera's timer button is tapped:
/// Off, then every whole second from 1 to [maxSeconds]. Scrolls
/// horizontally so all eleven options fit on narrow phones.
class TimerPickerStrip extends StatelessWidget {
  static const int maxSeconds = 10;

  final int selectedSeconds;
  final void Function(int seconds) onSelect;

  const TimerPickerStrip({
    super.key,
    required this.selectedSeconds,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        itemCount: maxSeconds + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (context, seconds) {
          final selected = seconds == selectedSeconds;
          return GestureDetector(
            onTap: () => onSelect(seconds),
            child: Container(
              constraints: const BoxConstraints(minWidth: 32),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: selected ? AppColors.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              alignment: Alignment.center,
              child: Text(
                seconds == 0 ? 'Off' : '${seconds}s',
                style: AppTextStyles.chip.copyWith(color: Colors.white),
              ),
            ),
          );
        },
      ),
    );
  }
}
