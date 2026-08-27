import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Matches both usages in the prototype: the Gallery/Compare/Slideshow
/// view switch on Timeline, and the Duration/Date/Milestone lock-rule
/// switch — both a row of equal-width, underline-highlighted segments.
class AppSegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final void Function(int index) onSelect;

  const AppSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(labels.length, (i) {
        final active = i == selectedIndex;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelect(i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: active ? AppColors.accent : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Text(
                labels[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? AppColors.ink : AppColors.inkFainter,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
