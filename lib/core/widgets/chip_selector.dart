import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// A single selectable chip — the dumb presentational unit behind both the
/// gym/photo day-of-week rows (multi-select) and the time/date preset rows
/// (single-select). Selection semantics live in the caller, not here.
class SelectorChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const SelectorChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(
            color: selected ? Colors.transparent : AppColors.hairline,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.chip.copyWith(
            color: selected ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class ChipRow extends StatelessWidget {
  final List<String> labels;
  final bool Function(int index) isSelected;
  final void Function(int index) onSelect;

  const ChipRow({
    super.key,
    required this.labels,
    required this.isSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: List.generate(
        labels.length,
        (i) => SelectorChip(
          label: labels[i],
          selected: isSelected(i),
          onTap: () => onSelect(i),
        ),
      ),
    );
  }
}
