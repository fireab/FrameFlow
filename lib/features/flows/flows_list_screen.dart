import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../services/flows/flow_status.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../../state/providers.dart';
import 'flow_details_screen.dart';
import 'flow_labels.dart';
import 'flow_setup_screens.dart';

/// Every Flow: the current one, past ones (Completed/Stopped), and the
/// archived ones tucked away below.
class FlowsListScreen extends ConsumerStatefulWidget {
  const FlowsListScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const FlowsListScreen()));

  @override
  ConsumerState<FlowsListScreen> createState() => _FlowsListScreenState();
}

class _FlowsListScreenState extends ConsumerState<FlowsListScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final flows = ref.watch(flowsProvider).valueOrNull ?? const [];
    final current = ref.watch(currentFlowProvider);
    final now = DateTime.now();
    final past = flows.reversed
        .where((f) => !isCurrentFlow(f, now) && !f.isArchived)
        .toList();
    final archived = flows.reversed.where((f) => f.isArchived).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.ink),
        title: const Text('Your Flows', style: AppTextStyles.stepTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
        children: [
          const Text('CURRENT', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.lg),
          if (current != null)
            _FlowRow(flow: current)
          else
            PrimaryButton(
              label: 'Start a new Flow',
              onPressed: () => CreateFlowScreen.open(context),
            ),
          const SizedBox(height: AppSpacing.screenH),
          const Text('PAST FLOWS', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.lg),
          if (past.isEmpty)
            Text(
              'Finished Flows show up here.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.inkFaint,
              ),
            ),
          for (final flow in past) _FlowRow(flow: flow),
          if (archived.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.screenH),
            GestureDetector(
              onTap: () => setState(() => _showArchived = !_showArchived),
              child: Row(
                children: [
                  Text(
                    'ARCHIVED (${archived.length})',
                    style: AppTextStyles.label,
                  ),
                  Icon(
                    _showArchived ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: AppColors.inkFaint,
                  ),
                ],
              ),
            ),
            if (_showArchived) ...[
              const SizedBox(height: AppSpacing.lg),
              for (final flow in archived) _FlowRow(flow: flow),
            ],
          ],
        ],
      ),
    );
  }
}

class _FlowRow extends StatelessWidget {
  final FlowEntity flow;
  const _FlowRow({required this.flow});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          onTap: () => FlowDetailsScreen.open(context, flow.id),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(flow.name, style: AppTextStyles.body),
                      const SizedBox(height: 2),
                      Text(
                        '${flowStatusLabel(flow, now)} · '
                        '${flowDateRangeText(flow)}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.inkFainter,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
