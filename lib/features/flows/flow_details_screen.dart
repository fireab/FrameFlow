import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../services/flows/flow_status.dart';
import '../../services/flows/reveal_dates.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../../state/providers.dart';
import 'flow_form_fields.dart';
import 'flow_labels.dart';
import 'flow_photos_screen.dart';
import 'flow_setup_screens.dart';
import 'flows_list_screen.dart';
import 'stop_flow_dialog.dart';

/// Everything about one Flow. A current (Active/Upcoming) Flow can be
/// edited within the agreed limits — start date locked, end date only
/// later, reveal dates only added in the future, rhythm freely — and
/// stopped (with a reason). A finished one is read-only and can be
/// archived or unarchived, with its photos one tap away.
class FlowDetailsScreen extends ConsumerWidget {
  final int flowId;

  const FlowDetailsScreen({super.key, required this.flowId});

  static Future<void> open(BuildContext context, int flowId) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FlowDetailsScreen(flowId: flowId),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flows = ref.watch(flowsProvider).valueOrNull ?? const [];
    final flow = flows.where((f) => f.id == flowId).firstOrNull;
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.ink),
        title: const Text('Flow', style: AppTextStyles.stepTitle),
        actions: [
          TextButton(
            onPressed: () => FlowsListScreen.open(context),
            child: const Text('All Flows'),
          ),
        ],
      ),
      body: flow == null
          ? const Center(child: CircularProgressIndicator())
          : isCurrentFlow(flow, now)
          ? _CurrentFlowBody(flow: flow)
          : _FinishedFlowBody(flow: flow),
    );
  }
}

class _Summary extends StatelessWidget {
  final FlowEntity flow;
  const _Summary({required this.flow});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final expected = flow.expectedResult;
    final reason = flow.stopReason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(flow.name, style: AppTextStyles.screenTitle),
        const SizedBox(height: 4),
        Text(
          '${flowStatusLabel(flow, now)} · ${flowProgressText(flow, now)}',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
        ),
        Text(
          flowDateRangeText(flow),
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
        ),
        if (flow.purpose.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.base),
          const Text('PURPOSE', style: AppTextStyles.label),
          const SizedBox(height: 4),
          Text(flow.purpose, style: AppTextStyles.body),
        ],
        if (expected != null) ...[
          const SizedBox(height: AppSpacing.base),
          const Text('EXPECTED RESULT', style: AppTextStyles.label),
          const SizedBox(height: 4),
          Text(expected, style: AppTextStyles.body),
        ],
        if (reason != null) ...[
          const SizedBox(height: AppSpacing.base),
          const Text('WHY IT WAS STOPPED', style: AppTextStyles.label),
          const SizedBox(height: 4),
          Text(reason, style: AppTextStyles.body),
        ],
      ],
    );
  }
}

class _CurrentFlowBody extends ConsumerWidget {
  final FlowEntity flow;
  const _CurrentFlowBody({required this.flow});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    final now = DateTime.now();
    final today = dateOnly(now);
    final end = flow.endDate;
    final reveals = flow.revealDayKeys.map(dayFromKey).toList();

    Future<void> save() => notifier.updateFlow(flow);

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
      children: [
        _Summary(flow: flow),
        const SizedBox(height: AppSpacing.base),
        PrimaryButton(
          label: 'Edit name, purpose and expected result',
          outlined: true,
          onPressed: () => _editAbout(context, flow, save),
        ),
        const _SectionDivider(),
        const Text('START DATE', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        DatePickerRow(
          value: flow.startDate,
          firstDate: flow.startDate,
          lastDate: flow.startDate,
          onChanged: null, // locked once the Flow exists
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('END DATE', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        if (end == null)
          PrimaryButton(
            label: 'Set an end date',
            onPressed: () => FinishFlowSetupScreen.open(context, flow),
          )
        else ...[
          DatePickerRow(
            value: end,
            // Only later — and never into the past.
            firstDate: end.isBefore(today) ? today : end,
            lastDate: addDays(end, 3 * 365),
            onChanged: (picked) {
              if (daysBetween(end, picked) <= 0) return;
              flow
                ..revealDayKeys = revealsAfterExtendingEnd(
                  reveals: reveals,
                  oldEnd: end,
                  newEnd: picked,
                ).map(dayKey).toList()
                ..endDate = picked;
              save();
            },
          ),
          const SizedBox(height: AppSpacing.lg2),
          const Text('REVEAL DATES', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.lg),
          for (final reveal in reveals)
            _RevealRow(
              day: reveal,
              past: daysBetween(reveal, today) > 0,
              isEnd: daysBetween(reveal, end) == 0,
            ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Add a reveal date',
            outlined: true,
            onPressed: () => _addReveal(context, flow, reveals, end, save),
          ),
        ],
        const _SectionDivider(),
        FlowScheduleFields(
          gymWeekdays: flow.gymWeekdays,
          gymTimeMinutesOfDay: flow.gymTimeMinutesOfDay,
          photoWeekdays: flow.photoWeekdays,
          photoTimeMinutesOfDay: flow.photoTimeMinutesOfDay,
          maxPhotosPerDay: flow.maxPhotosPerDay,
          onGymWeekdaysChanged: (v) {
            flow.gymWeekdaysMask = _mask(v);
            save();
          },
          onGymTimeChanged: (v) {
            flow.gymTimeMinutesOfDay = v;
            save();
          },
          onPhotoWeekdaysChanged: (v) {
            if (!v.contains(true)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Keep at least one photo day.')),
              );
              return;
            }
            flow.photoWeekdaysMask = _mask(v);
            save();
          },
          onPhotoTimeChanged: (v) {
            flow.photoTimeMinutesOfDay = v;
            save();
          },
          onMaxPhotosPerDayChanged: (v) {
            flow.maxPhotosPerDay = v;
            save();
          },
        ),
        const _SectionDivider(),
        PrimaryButton(
          label: 'Stop this Flow',
          outlined: true,
          onPressed: () async {
            final reason = await showStopFlowDialog(context, flow);
            if (reason == null) return;
            await notifier.stopFlow(flow, reason);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Stopping ends the Flow before ${end == null ? 'its end date' : formatDay(end)} '
          'and reveals all its photos. A Flow that reaches its end date '
          'completes on its own.',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
        ),
      ],
    );
  }

  Future<void> _addReveal(
    BuildContext context,
    FlowEntity flow,
    List<DateTime> reveals,
    DateTime end,
    Future<void> Function() save,
  ) async {
    final tomorrow = addDays(dateOnly(DateTime.now()), 1);
    final lastPossible = addDays(end, -1);
    if (lastPossible.isBefore(tomorrow)) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: tomorrow,
      firstDate: tomorrow,
      lastDate: lastPossible,
    );
    if (picked == null || !context.mounted) return;
    final updated = revealsWithAdded(reveals, picked);
    final problem = validateRevealDates(flow.startDate, end, updated);
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(revealProblemText(problem))));
      return;
    }
    flow.revealDayKeys = updated.map(dayKey).toList();
    await save();
  }

  Future<void> _editAbout(
    BuildContext context,
    FlowEntity flow,
    Future<void> Function() save,
  ) async {
    var name = flow.name;
    var purpose = flow.purpose;
    var expected = flow.expectedResult ?? '';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          22,
          22,
          22 + MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlowTextField(
              label: 'NAME',
              hint: 'e.g. Summer cut',
              initialValue: name,
              onChanged: (v) => name = v,
            ),
            const SizedBox(height: AppSpacing.base),
            FlowTextField(
              label: 'PURPOSE',
              hint: 'e.g. Lose fat while keeping strength',
              initialValue: purpose,
              maxLines: 3,
              onChanged: (v) => purpose = v,
            ),
            const SizedBox(height: AppSpacing.base),
            FlowTextField(
              label: 'EXPECTED RESULT (OPTIONAL)',
              hint: 'e.g. Visible abs by the end date',
              initialValue: expected,
              maxLines: 3,
              onChanged: (v) => expected = v,
            ),
            const SizedBox(height: AppSpacing.screenH),
            PrimaryButton(
              label: 'Save',
              onPressed: () => Navigator.of(sheetContext).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (name.trim().isEmpty || purpose.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A Flow needs a name and a purpose.')),
        );
      }
      return;
    }
    flow
      ..name = name.trim()
      ..purpose = purpose.trim()
      ..expectedResult = expected.trim().isEmpty ? null : expected.trim();
    await save();
  }
}

class _FinishedFlowBody extends ConsumerWidget {
  final FlowEntity flow;
  const _FinishedFlowBody({required this.flow});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(appNotifierProvider.notifier);
    final photoCount = (ref.watch(photosProvider).valueOrNull ?? const [])
        .where((p) => p.flowId == flow.id)
        .length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
      children: [
        _Summary(flow: flow),
        const _SectionDivider(),
        PrimaryButton(
          label: 'View its $photoCount photo${photoCount == 1 ? '' : 's'}',
          onPressed: () => FlowPhotosScreen.open(context, flow),
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: flow.isArchived ? 'Unarchive' : 'Archive',
          outlined: true,
          onPressed: () => flow.isArchived
              ? notifier.unarchiveFlow(flow)
              : notifier.archiveFlow(flow),
        ),
      ],
    );
  }
}

class _RevealRow extends StatelessWidget {
  final DateTime day;
  final bool past;
  final bool isEnd;
  const _RevealRow({
    required this.day,
    required this.past,
    required this.isEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            past ? Icons.lock_open : Icons.lock_outline,
            size: 16,
            color: past ? AppColors.inkFainter : AppColors.accent,
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            formatDay(day) + (isEnd ? '  (end date)' : ''),
            style: AppTextStyles.body.copyWith(
              color: past ? AppColors.inkFaint : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: AppSpacing.screenH),
    child: Divider(height: 1, color: AppColors.hairline),
  );
}

int _mask(List<bool> days) {
  var mask = 0;
  for (var i = 0; i < days.length; i++) {
    if (days[i]) mask |= 1 << i;
  }
  return mask;
}
