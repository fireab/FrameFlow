import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/weight_conversion.dart';

const List<String> _monthAbbrev = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

class WeightEntryRow extends StatelessWidget {
  final double displayValue;
  final String displayUnit;
  final DateTime loggedAt;
  final VoidCallback onDelete;

  const WeightEntryRow({
    super.key,
    required this.displayValue,
    required this.displayUnit,
    required this.loggedAt,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final hour12 = loggedAt.hour % 12 == 0 ? 12 : loggedAt.hour % 12;
    final minute = loggedAt.minute.toString().padLeft(2, '0');
    final ampm = loggedAt.hour < 12 ? 'AM' : 'PM';
    final dateText =
        '${_monthAbbrev[loggedAt.month - 1]} ${loggedAt.day} · $hour12:$minute $ampm';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatWeight(displayValue)} $displayUnit',
                  style: const TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dateText,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onDelete,
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: AppColors.inkFainter,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
