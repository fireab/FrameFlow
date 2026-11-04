import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/schedule_summary.dart';
import '../../core/widgets/chip_selector.dart';
import '../../core/widgets/stepper_row.dart';
import '../../core/widgets/time_picker_row.dart';
import '../../services/flows/reveal_dates.dart';
import '../../state/flow_draft.dart';
import 'flow_labels.dart';

/// Building blocks shared by the create-a-Flow wizard and the Flow details
/// screen. All of them are "dumb": they show a value and report changes,
/// leaving what to do with them to the caller.

class FlowTextField extends StatelessWidget {
  final String label;
  final String hint;
  final String initialValue;
  final int maxLines;
  final ValueChanged<String> onChanged;

  const FlowTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.initialValue,
    required this.onChanged,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        TextFormField(
          initialValue: initialValue,
          onChanged: onChanged,
          maxLines: maxLines,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            color: AppColors.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              borderSide: const BorderSide(color: AppColors.hairline),
            ),
          ),
        ),
      ],
    );
  }
}

/// A tappable date row opening the platform date picker, limited to
/// [firstDate]..[lastDate]. With [onChanged] null it is shown locked.
class DatePickerRow extends StatelessWidget {
  final DateTime value;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime>? onChanged;

  const DatePickerRow({
    super.key,
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value.isBefore(firstDate)
          ? firstDate
          : (value.isAfter(lastDate) ? lastDate : value),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) onChanged?.call(dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final locked = onChanged == null;
    return GestureDetector(
      onTap: locked ? null : () => _pick(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                formatDay(value),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: locked ? AppColors.inkFaint : AppColors.ink,
                ),
              ),
            ),
            Icon(
              locked ? Icons.lock_outline : Icons.calendar_today,
              size: 16,
              color: locked ? AppColors.inkFainter : AppColors.accent,
            ),
          ],
        ),
      ),
    );
  }
}

/// How many reveal dates + the dates themselves. Reveals are planned
/// within [planStart]..[end] (for a brand-new Flow that's its start date;
/// for an existing one, today), the last always being [end]. Changing the
/// count re-spreads them evenly; each date except the last can then be
/// moved, and [problem] explains any rule the result breaks.
class RevealDatesEditor extends StatelessWidget {
  final DateTime planStart;
  final DateTime end;
  final List<DateTime> reveals;
  final RevealDatesProblem? problem;
  final ValueChanged<List<DateTime>> onChanged;

  const RevealDatesEditor({
    super.key,
    required this.planStart,
    required this.end,
    required this.reveals,
    required this.problem,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final max = maxRevealCount(planStart, end);
    final count = reveals.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('HOW MANY REVEAL DATES', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        StepperRow(
          labelBuilder: (v) => '$v of $max reveal${max == 1 ? '' : 's'}',
          value: count,
          onDecrement: () {
            if (count > 1) {
              onChanged(spreadRevealDates(planStart, end, count - 1));
            }
          },
          onIncrement: () {
            if (count < max) {
              onChanged(spreadRevealDates(planStart, end, count + 1));
            }
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Your photos stay locked until a reveal date. You can have up to '
          '1 reveal per 2 weeks; the end date is always the last one.',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('REVEAL DATES', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        for (var i = 0; i < count; i++) ...[
          DatePickerRow(
            value: reveals[i],
            firstDate: planStart,
            lastDate: end,
            onChanged: i == count - 1
                ? null // the end date — moves only with the end date itself
                : (picked) {
                    final updated = List<DateTime>.of(reveals)..[i] = picked;
                    onChanged(updated);
                  },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (problem != null)
          Text(
            revealProblemText(problem!),
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.danger),
          ),
      ],
    );
  }
}

/// Gym days + time, photo days (up to [maxPhotoWeekdaysPerFlow]) + time,
/// and the daily photo limit.
class FlowScheduleFields extends StatelessWidget {
  final List<bool> gymWeekdays;
  final int gymTimeMinutesOfDay;
  final List<bool> photoWeekdays;
  final int photoTimeMinutesOfDay;
  final int maxPhotosPerDay;
  final ValueChanged<List<bool>> onGymWeekdaysChanged;
  final ValueChanged<int> onGymTimeChanged;
  final ValueChanged<List<bool>> onPhotoWeekdaysChanged;
  final ValueChanged<int> onPhotoTimeChanged;
  final ValueChanged<int> onMaxPhotosPerDayChanged;

  const FlowScheduleFields({
    super.key,
    required this.gymWeekdays,
    required this.gymTimeMinutesOfDay,
    required this.photoWeekdays,
    required this.photoTimeMinutesOfDay,
    required this.maxPhotosPerDay,
    required this.onGymWeekdaysChanged,
    required this.onGymTimeChanged,
    required this.onPhotoWeekdaysChanged,
    required this.onPhotoTimeChanged,
    required this.onMaxPhotosPerDayChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('GYM DAYS', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        ChipRow(
          labels: weekdayLabels,
          isSelected: (i) => gymWeekdays[i],
          onSelect: (i) =>
              onGymWeekdaysChanged(List.of(gymWeekdays)..[i] = !gymWeekdays[i]),
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('GYM TIME', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        TimePickerRow(
          minutesOfDay: gymTimeMinutesOfDay,
          onChanged: onGymTimeChanged,
        ),
        const SizedBox(height: AppSpacing.screenH),
        const Divider(height: 1, color: AppColors.hairline),
        const SizedBox(height: AppSpacing.screenH),
        const Text(
          'PROGRESS PHOTO DAYS (UP TO $maxPhotoWeekdaysPerFlow)',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: AppSpacing.lg),
        ChipRow(
          labels: weekdayLabels,
          isSelected: (i) => photoWeekdays[i],
          onSelect: (i) {
            final turningOn = !photoWeekdays[i];
            if (turningOn &&
                photoWeekdays.where((d) => d).length >=
                    maxPhotoWeekdaysPerFlow) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'You can pick up to $maxPhotoWeekdaysPerFlow photo days.',
                  ),
                ),
              );
              return;
            }
            onPhotoWeekdaysChanged(List.of(photoWeekdays)..[i] = turningOn);
          },
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('PHOTO TIME', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        TimePickerRow(
          minutesOfDay: photoTimeMinutesOfDay,
          onChanged: onPhotoTimeChanged,
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('PHOTOS ALLOWED PER DAY', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        StepperRow(
          labelBuilder: (v) => 'Up to $v photo${v == 1 ? '' : 's'} per day',
          value: maxPhotosPerDay,
          onDecrement: () =>
              onMaxPhotosPerDayChanged((maxPhotosPerDay - 1).clamp(1, 10)),
          onIncrement: () =>
              onMaxPhotosPerDayChanged((maxPhotosPerDay + 1).clamp(1, 10)),
        ),
      ],
    );
  }
}
