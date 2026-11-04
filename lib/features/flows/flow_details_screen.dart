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
import 'confirm_with_pin.dart';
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

/// Edits go into a draft copy and are only written by **Save changes**;
/// leaving with unsaved edits asks whether to discard them.
class _CurrentFlowBody extends ConsumerStatefulWidget {
  final FlowEntity flow;
  const _CurrentFlowBody({required this.flow});

  @override
  ConsumerState<_CurrentFlowBody> createState() => _CurrentFlowBodyState();
}

class _CurrentFlowBodyState extends ConsumerState<_CurrentFlowBody> {
  late FlowEntity _draft = _copyOf(widget.flow);
  bool _saving = false;

  bool get _dirty => !_sameEditableFields(_draft, widget.flow);

  @override
  void didUpdateWidget(covariant _CurrentFlowBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A fresh copy arrived from the database (e.g. just saved): adopt it
    // unless the user is in the middle of editing.
    if (_sameEditableFields(_draft, oldWidget.flow)) {
      _draft = _copyOf(widget.flow);
    }
  }

  void _edit(void Function(FlowEntity draft) change) =>
      setState(() => change(_draft));

  Future<void> _save() async {
    if (!_dirty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(appNotifierProvider.notifier).updateFlow(_copyOf(_draft));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Flow saved')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmLeave() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your edits to this Flow haven\'t been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _draft = _copyOf(widget.flow));
      Navigator.of(context).pop();
    }
  }

  Future<void> _stop() async {
    final flow = widget.flow;
    final reason = await showStopFlowDialog(context, flow);
    if (reason == null || !mounted) return;
    final confirmed = await requirePin(context, ref, purpose: 'Stop Flow');
    if (!confirmed) return;
    await ref.read(appNotifierProvider.notifier).stopFlow(flow, reason);
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final today = dateOnly(DateTime.now());
    final end = draft.endDate;
    final savedEnd = widget.flow.endDate;
    final reveals = draft.revealDayKeys.map(dayFromKey).toList();

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
              children: [
                _Summary(flow: draft),
                const SizedBox(height: AppSpacing.base),
                PrimaryButton(
                  label: 'Edit name, purpose and expected result',
                  outlined: true,
                  onPressed: _editAbout,
                ),
                const _SectionDivider(),
                const Text('START DATE', style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.lg),
                DatePickerRow(
                  value: draft.startDate,
                  firstDate: draft.startDate,
                  lastDate: draft.startDate,
                  onChanged: null, // locked once the Flow exists
                ),
                const SizedBox(height: AppSpacing.lg2),
                const Text('END DATE', style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.lg),
                if (end == null || savedEnd == null)
                  PrimaryButton(
                    label: 'Set an end date',
                    onPressed: () =>
                        FinishFlowSetupScreen.open(context, widget.flow),
                  )
                else ...[
                  DatePickerRow(
                    value: end,
                    // Only later than the saved end — never into the past.
                    firstDate: savedEnd.isBefore(today) ? today : savedEnd,
                    lastDate: addDays(savedEnd, 3 * 365),
                    onChanged: (picked) {
                      if (daysBetween(end, picked) == 0) return;
                      // Re-plan from the saved reveals, so moving the end
                      // date back and forth before saving stays consistent.
                      final saved = widget.flow.revealDayKeys
                          .map(dayFromKey)
                          .toList();
                      _edit(
                        (d) => d
                          ..revealDayKeys =
                              (daysBetween(savedEnd, picked) == 0
                                      ? saved
                                      : revealsAfterExtendingEnd(
                                          reveals: saved,
                                          oldEnd: savedEnd,
                                          newEnd: picked,
                                        ))
                                  .map(dayKey)
                                  .toList()
                          ..endDate = picked,
                      );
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
                    onPressed: () => _addReveal(reveals, end),
                  ),
                ],
                const _SectionDivider(),
                FlowScheduleFields(
                  gymWeekdays: draft.gymWeekdays,
                  gymTimeMinutesOfDay: draft.gymTimeMinutesOfDay,
                  photoWeekdays: draft.photoWeekdays,
                  photoTimeMinutesOfDay: draft.photoTimeMinutesOfDay,
                  maxPhotosPerDay: draft.maxPhotosPerDay,
                  onGymWeekdaysChanged: (v) =>
                      _edit((d) => d.gymWeekdaysMask = _mask(v)),
                  onGymTimeChanged: (v) =>
                      _edit((d) => d.gymTimeMinutesOfDay = v),
                  onPhotoWeekdaysChanged: (v) {
                    if (!v.contains(true)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Keep at least one photo day.'),
                        ),
                      );
                      return;
                    }
                    _edit((d) => d.photoWeekdaysMask = _mask(v));
                  },
                  onPhotoTimeChanged: (v) =>
                      _edit((d) => d.photoTimeMinutesOfDay = v),
                  onMaxPhotosPerDayChanged: (v) =>
                      _edit((d) => d.maxPhotosPerDay = v),
                ),
                const _SectionDivider(),
                PrimaryButton(
                  label: 'Stop this Flow',
                  outlined: true,
                  onPressed: _stop,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Stopping ends the Flow before '
                  '${savedEnd == null ? 'its end date' : formatDay(savedEnd)} '
                  'and reveals all its photos. It needs a reason and your '
                  'PIN. A Flow that reaches its end date completes on its own.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
              child: PrimaryButton(
                label: _saving
                    ? 'Saving…'
                    : (_dirty ? 'Save changes' : 'No changes to save'),
                onPressed: _dirty && !_saving ? _save : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addReveal(List<DateTime> reveals, DateTime end) async {
    final tomorrow = addDays(dateOnly(DateTime.now()), 1);
    final lastPossible = addDays(end, -1);
    if (lastPossible.isBefore(tomorrow)) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: tomorrow,
      firstDate: tomorrow,
      lastDate: lastPossible,
    );
    if (picked == null || !mounted) return;
    final updated = revealsWithAdded(reveals, picked);
    final problem = validateRevealDates(_draft.startDate, end, updated);
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(revealProblemText(problem))));
      return;
    }
    _edit((d) => d.revealDayKeys = updated.map(dayKey).toList());
  }

  Future<void> _editAbout() async {
    var name = _draft.name;
    var purpose = _draft.purpose;
    var expected = _draft.expectedResult ?? '';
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
        child: SingleChildScrollView(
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
                label: 'Done',
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (name.trim().isEmpty || purpose.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A Flow needs a name and a purpose.')),
      );
      return;
    }
    _edit(
      (d) => d
        ..name = name.trim()
        ..purpose = purpose.trim()
        ..expectedResult = expected.trim().isEmpty ? null : expected.trim(),
    );
  }
}

/// A detached copy, so edits don't touch the object the database stream
/// handed out until the user saves.
FlowEntity _copyOf(FlowEntity f) => FlowEntity(
  id: f.id,
  name: f.name,
  purpose: f.purpose,
  expectedResult: f.expectedResult,
  startDate: f.startDate,
  endDate: f.endDate,
  revealDayKeys: List.of(f.revealDayKeys),
  gymWeekdaysMask: f.gymWeekdaysMask,
  gymTimeMinutesOfDay: f.gymTimeMinutesOfDay,
  photoWeekdaysMask: f.photoWeekdaysMask,
  photoTimeMinutesOfDay: f.photoTimeMinutesOfDay,
  maxPhotosPerDay: f.maxPhotosPerDay,
  stoppedAt: f.stoppedAt,
  stopReason: f.stopReason,
  archivedAt: f.archivedAt,
  createdAt: f.createdAt,
);

bool _sameEditableFields(FlowEntity a, FlowEntity b) =>
    a.name == b.name &&
    a.purpose == b.purpose &&
    a.expectedResult == b.expectedResult &&
    a.endDate == b.endDate &&
    _sameInts(a.revealDayKeys, b.revealDayKeys) &&
    a.gymWeekdaysMask == b.gymWeekdaysMask &&
    a.gymTimeMinutesOfDay == b.gymTimeMinutesOfDay &&
    a.photoWeekdaysMask == b.photoWeekdaysMask &&
    a.photoTimeMinutesOfDay == b.photoTimeMinutesOfDay &&
    a.maxPhotosPerDay == b.maxPhotosPerDay;

bool _sameInts(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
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
          onPressed: () async {
            if (flow.isArchived) {
              await notifier.unarchiveFlow(flow);
              return;
            }
            final confirmed = await confirmWithWarningAndPin(
              context,
              ref,
              title: 'Archive "${flow.name}"?',
              warning:
                  'It moves out of Past Flows into the Archived section of '
                  'Your Flows. Its photos and history are kept, and you can '
                  'unarchive it any time.',
              confirmLabel: 'Archive',
            );
            if (confirmed) await notifier.archiveFlow(flow);
          },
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
          Flexible(
            child: Text(
              formatDay(day) + (isEnd ? '  (end date)' : ''),
              style: AppTextStyles.body.copyWith(
                color: past ? AppColors.inkFaint : AppColors.ink,
              ),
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
