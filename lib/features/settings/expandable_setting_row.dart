import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The prototype mounts/unmounts each accordion panel instantly (no CSS
/// transition on that block) — `AnimatedSize` here is a deliberate small
/// native-feel improvement over a literal port, not a fidelity
/// requirement (the prototype is an HTML mockup tool limitation, not an
/// intentional design choice).
class ExpandableSettingRow extends StatelessWidget {
  final String title;
  final String summary;
  final bool expanded;
  final VoidCallback onTap;
  final Widget child;

  const ExpandableSettingRow({
    super.key,
    required this.title,
    required this.summary,
    required this.expanded,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.hairline)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  // Collapsed: a compact single-line preview, truncated
                  // with an ellipsis if it doesn't fit. Expanded: the full
                  // text, wrapping onto as many lines as it needs — a
                  // day list like "Sun/Mon/Tue/Wed/Thu" was getting cut
                  // off here even after opening the section, since this
                  // header row doesn't otherwise change when expanded.
                  child: Text(
                    summary,
                    textAlign: TextAlign.right,
                    overflow: expanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
                    maxLines: expanded ? null : 1,
                    softWrap: expanded,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: AppColors.inkFainter,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: expanded
              ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.hairline),
                    ),
                  ),
                  child: child,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
