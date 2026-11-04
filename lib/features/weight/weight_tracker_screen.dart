import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/weight_conversion.dart';
import '../../core/widgets/primary_button.dart';
import '../../services/storage/entities/weight_entry_entity.dart';
import '../../state/app_notifier.dart';
import '../../state/providers.dart';
import 'add_weight_sheet.dart';
import 'weight_chart.dart';
import 'weight_entry_row.dart';

class WeightTrackerScreen extends ConsumerStatefulWidget {
  const WeightTrackerScreen({super.key});

  @override
  ConsumerState<WeightTrackerScreen> createState() =>
      _WeightTrackerScreenState();
}

class _WeightTrackerScreenState extends ConsumerState<WeightTrackerScreen> {
  // Captured while the screen is alive: Riverpod forbids touching `ref`
  // inside dispose(), which is exactly where the flush below has to run.
  late final AppNotifier _notifier;

  @override
  void initState() {
    super.initState();
    _notifier = ref.read(appNotifierProvider.notifier);
  }

  @override
  void dispose() {
    // The weight screen is the one deferred-backup flush point that isn't
    // app-wide lifecycle — leaving it (back button, swipe-back) is the
    // normal "done editing" signal, distinct from backgrounding the whole
    // app (handled separately in `AppNotifier.handleAppLifecycleChange`).
    _notifier.flushBackupIfDirty();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(weightEntriesProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final notifier = ref.read(appNotifierProvider.notifier);

    final entries = List<WeightEntryEntity>.from(
      entriesAsync.valueOrNull ?? const [],
    )..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    final unit = settingsAsync.valueOrNull?.weightUnit ?? 'kg';

    final points = entries
        .map(
          (e) => WeightPoint(
            date: e.loggedAt,
            value: convertWeight(e.value, e.unit, unit),
          ),
        )
        .toList();

    final latest = entries.isEmpty ? null : entries.last;
    final previous = entries.length < 2 ? null : entries[entries.length - 2];
    double? delta;
    if (latest != null && previous != null) {
      delta =
          convertWeight(latest.value, latest.unit, unit) -
          convertWeight(previous.value, previous.unit, unit);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.ink),
        title: const Text('Weight', style: AppTextStyles.stepTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          8,
          AppSpacing.screenH,
          28,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.06),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      latest == null
                          ? '—'
                          : formatWeight(
                              convertWeight(latest.value, latest.unit, unit),
                            ),
                      style: const TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 6),
                      child: Text(
                        unit,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ),
                    if (delta != null) ...[
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _DeltaBadge(delta: delta),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.screenGap),
                WeightChart(points: points, unit: unit),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.screenH),
          PrimaryButton(
            label: 'Log weight',
            onPressed: () => showAddWeightSheet(context, unit),
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (entries.isNotEmpty) ...[
            const Text('History', style: AppTextStyles.label),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
              ),
              child: Column(
                children: [
                  for (var i = entries.length - 1; i >= 0; i--) ...[
                    if (i != entries.length - 1)
                      const Divider(height: 1, color: AppColors.hairline),
                    WeightEntryRow(
                      displayValue: convertWeight(
                        entries[i].value,
                        entries[i].unit,
                        unit,
                      ),
                      displayUnit: unit,
                      loggedAt: entries[i].loggedAt,
                      onDelete: () =>
                          _confirmDelete(context, notifier, entries[i].id),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, AppNotifier notifier, int id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete entry?'),
        content: const Text('This weight reading will be removed for good.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              notifier.deleteWeightEntry(id);
              Navigator.of(context).pop();
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  final double delta;
  const _DeltaBadge({required this.delta});

  @override
  Widget build(BuildContext context) {
    final isDown = delta < 0;
    final isFlat = delta.abs() < 0.05;
    final color = isFlat
        ? AppColors.inkFaint
        : (isDown ? AppColors.info : AppColors.danger);
    final icon = isFlat
        ? Icons.remove
        : (isDown ? Icons.arrow_downward : Icons.arrow_upward);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            formatWeight(delta.abs()),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
