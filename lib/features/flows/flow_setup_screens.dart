import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../../state/providers.dart';
import 'flow_wizard.dart';

/// "Start a new Flow" — the full wizard as its own screen, for users who
/// already finished onboarding and have no Active or Upcoming Flow.
class CreateFlowScreen extends ConsumerWidget {
  const CreateFlowScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const CreateFlowScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: FlowWizard.newFlow(
          onExit: () => Navigator.of(context).pop(),
          onCreate: (draft) async {
            await notifier.createFlow(draft);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}

/// Lets a user whose plan was converted from before Flows existed give it
/// an end date and reveal dates.
class FinishFlowSetupScreen extends ConsumerWidget {
  final FlowEntity flow;

  const FinishFlowSetupScreen({super.key, required this.flow});

  static Future<void> open(BuildContext context, FlowEntity flow) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FinishFlowSetupScreen(flow: flow),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: FlowWizard.finishSetup(
          converting: flow,
          onExit: () => Navigator.of(context).pop(),
          onFinishSetup: (end, reveals) async {
            await notifier.finishConvertedFlowSetup(flow, end, reveals);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}
