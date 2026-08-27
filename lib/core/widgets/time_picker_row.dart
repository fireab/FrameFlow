import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/schedule_summary.dart';

/// Tapping opens the platform time picker so the user can set any time,
/// not just a fixed preset — replaces the earlier 3-chip preset row.
class TimePickerRow extends StatelessWidget {
  final int minutesOfDay;
  final void Function(int minutesOfDay) onChanged;

  const TimePickerRow({
    super.key,
    required this.minutesOfDay,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final initial = TimeOfDay(
      hour: minutesOfDay ~/ 60,
      minute: minutesOfDay % 60,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      onChanged(picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _pick(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              minutesToLabel(minutesOfDay),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.access_time, size: 16, color: AppColors.accent),
                SizedBox(width: 6),
                Text(
                  'Change',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
