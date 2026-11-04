import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/providers.dart';
import 'flow_details_screen.dart';
import 'flow_labels.dart';
import 'flow_setup_screens.dart';

/// Top of the Timeline: which Flow you're looking at and where it stands.
///
/// - Active/Upcoming Flow → name, progress ("Day 12 of 90 · 78 days left")
///   and the next reveal date; tap for details.
/// - A converted plan with no end date yet → a prompt to finish setting
///   it up.
/// - No current Flow → the last one's outcome and "Start a new Flow".
class FlowHeaderCard extends ConsumerWidget {
  const FlowHeaderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(displayedFlowProvider);
    final current = ref.watch(currentFlowProvider);
    final now = DateTime.now();

    if (flow == null) {
      return _Card(
        child: _NoFlow(onStart: () => CreateFlowScreen.open(context)),
      );
    }

    final next = nextRevealDate(flow, now);
    return _Card(
      onTap: () => FlowDetailsScreen.open(context, flow.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  flow.name,
                  style: AppTextStyles.statNumber,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _StatusChip(
                label: flowStatusLabel(flow, now),
                highlighted: current != null,
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.inkFainter,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              flowProgressText(flow, now),
              if (current != null && next != null)
                'Next reveal ${formatDay(next)}',
            ].join(' · '),
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
          ),
          if (current != null && flow.endDate == null) ...[
            const SizedBox(height: AppSpacing.screenGap),
            PrimaryButton(
              label: 'Set an end date for this Flow',
              onPressed: () => FinishFlowSetupScreen.open(context, flow),
            ),
          ],
          if (current == null) ...[
            const SizedBox(height: AppSpacing.screenGap),
            PrimaryButton(
              label: 'Start a new Flow',
              onPressed: () => CreateFlowScreen.open(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoFlow extends StatelessWidget {
  final VoidCallback onStart;
  const _NoFlow({required this.onStart});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('No active Flow', style: AppTextStyles.statNumber),
        const SizedBox(height: 4),
        Text(
          'Start a Flow to plan your gym and photo days and when your '
          'photos get revealed.',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
        ),
        const SizedBox(height: AppSpacing.screenGap),
        PrimaryButton(label: 'Start a new Flow', onPressed: onStart),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final bool highlighted;
  const _StatusChip({required this.label, required this.highlighted});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.accent : AppColors.panel,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Text(
        label,
        style: AppTextStyles.chip.copyWith(
          fontSize: 11.5,
          color: highlighted ? Colors.white : AppColors.inkFaint,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Card({required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}
