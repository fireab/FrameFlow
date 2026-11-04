import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../services/flows/reveal_dates.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../onboarding/onboarding_step_header.dart';
import '../../state/flow_draft.dart';
import 'flow_form_fields.dart';

enum _WizardPage { about, dates, reveals, rhythm }

/// Step-by-step Flow setup, used in two ways:
///
/// - **New Flow** (onboarding and "Start a new Flow"): about → dates →
///   reveal dates → gym/photo rhythm, then [onCreate] with the draft.
/// - **Finish setup** of a Flow converted from the pre-Flows plan
///   ([converting] set): only its end date and reveal dates, then
///   [onFinishSetup]. Its start date and rhythm already exist.
///
/// [onExit] runs when the user backs out of the first page.
class FlowWizard extends StatefulWidget {
  final FlowEntity? converting;
  final Future<void> Function(FlowDraft draft)? onCreate;
  final Future<void> Function(DateTime end, List<DateTime> reveals)?
  onFinishSetup;
  final VoidCallback? onExit;
  final String finishLabel;

  const FlowWizard.newFlow({
    super.key,
    required Future<void> Function(FlowDraft draft) this.onCreate,
    this.onExit,
    this.finishLabel = 'Create Flow',
  }) : converting = null,
       onFinishSetup = null;

  const FlowWizard.finishSetup({
    super.key,
    required FlowEntity this.converting,
    required Future<void> Function(DateTime end, List<DateTime> reveals)
    this.onFinishSetup,
    this.onExit,
  }) : onCreate = null,
       finishLabel = 'Save';

  @override
  State<FlowWizard> createState() => _FlowWizardState();
}

class _FlowWizardState extends State<FlowWizard> {
  late final FlowDraft _draft;
  late final List<_WizardPage> _pages;
  int _pageIndex = 0;
  bool _saving = false;

  bool get _isConverting => widget.converting != null;
  DateTime get _today => dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    final converting = widget.converting;
    if (converting == null) {
      _draft = FlowDraft.startingToday();
      _pages = _WizardPage.values;
    } else {
      final end = addDays(_today, 89);
      _draft = FlowDraft(
        name: converting.name,
        start: converting.startDate,
        end: end,
        reveals: spreadRevealDates(_today, end, 3),
      );
      _pages = const [_WizardPage.dates, _WizardPage.reveals];
    }
  }

  /// Reveals are planned from the start date for a new Flow, but only
  /// from today for a converted one — its start may lie months back.
  DateTime get _planStart =>
      _isConverting && _draft.start.isBefore(_today) ? _today : _draft.start;

  _WizardPage get _page => _pages[_pageIndex];

  RevealDatesProblem? get _revealProblem =>
      validateRevealDates(_draft.start, _draft.end, _draft.reveals);

  bool get _canContinue => switch (_page) {
    _WizardPage.about => _draft.hasAbout,
    _WizardPage.dates =>
      flowLengthDays(_draft.start, _draft.end) >= minFlowLengthDays,
    _WizardPage.reveals => _revealProblem == null,
    _WizardPage.rhythm => _draft.hasPhotoDay,
  };

  void _respreadKeepingCount() {
    _draft.reveals = spreadRevealDates(
      _planStart,
      _draft.end,
      _draft.reveals.length,
    );
  }

  void _back() {
    if (_pageIndex == 0) {
      widget.onExit?.call();
    } else {
      setState(() => _pageIndex--);
    }
  }

  Future<void> _next() async {
    if (!_canContinue || _saving) return;
    if (_pageIndex < _pages.length - 1) {
      setState(() => _pageIndex++);
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isConverting) {
        await widget.onFinishSetup!(_draft.end, _draft.reveals);
      } else {
        await widget.onCreate!(_draft);
      }
    } catch (e) {
      // Never leave the user tapping a button that silently does nothing.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? e.message
                  : "Couldn't save your Flow — please try again.",
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _title => switch (_page) {
    _WizardPage.about => 'Create your Flow',
    _WizardPage.dates => _isConverting ? 'When does it end?' : 'Set the dates',
    _WizardPage.reveals => 'Reveal dates',
    _WizardPage.rhythm => 'Set your rhythm',
  };

  @override
  Widget build(BuildContext context) {
    final isLast = _pageIndex == _pages.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingStepHeader(
          title: _title,
          onBack: (_pageIndex == 0 && widget.onExit == null) ? null : _back,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
          child: Text(
            'Step ${_pageIndex + 1} of ${_pages.length}',
            style: AppTextStyles.caption.copyWith(color: AppColors.inkFaint),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
            child: _buildPage(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: PrimaryButton(
            label: _saving
                ? 'Saving…'
                : (isLast ? widget.finishLabel : 'Continue'),
            onPressed: _canContinue && !_saving ? _next : null,
          ),
        ),
      ],
    );
  }

  Widget _buildPage() => switch (_page) {
    _WizardPage.about => _buildAbout(),
    _WizardPage.dates => _buildDates(),
    _WizardPage.reveals => RevealDatesEditor(
      planStart: _planStart,
      end: _draft.end,
      reveals: _draft.reveals,
      problem: _revealProblem,
      onChanged: (reveals) => setState(() => _draft.reveals = reveals),
    ),
    _WizardPage.rhythm => FlowScheduleFields(
      gymWeekdays: _draft.gymWeekdays,
      gymTimeMinutesOfDay: _draft.gymTimeMinutesOfDay,
      photoWeekdays: _draft.photoWeekdays,
      photoTimeMinutesOfDay: _draft.photoTimeMinutesOfDay,
      maxPhotosPerDay: _draft.maxPhotosPerDay,
      onGymWeekdaysChanged: (v) => setState(() => _draft.gymWeekdays = v),
      onGymTimeChanged: (v) => setState(() => _draft.gymTimeMinutesOfDay = v),
      onPhotoWeekdaysChanged: (v) => setState(() => _draft.photoWeekdays = v),
      onPhotoTimeChanged: (v) =>
          setState(() => _draft.photoTimeMinutesOfDay = v),
      onMaxPhotosPerDayChanged: (v) =>
          setState(() => _draft.maxPhotosPerDay = v),
    ),
  };

  Widget _buildAbout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A Flow is one plan with a start and an end. Give it a name and '
          'say what it is for.',
          style: AppTextStyles.body.copyWith(color: AppColors.inkFaint),
        ),
        const SizedBox(height: AppSpacing.screenH),
        FlowTextField(
          label: 'NAME',
          hint: 'e.g. Summer cut',
          initialValue: _draft.name,
          onChanged: (v) => setState(() => _draft.name = v),
        ),
        const SizedBox(height: AppSpacing.lg2),
        FlowTextField(
          label: 'PURPOSE',
          hint: 'e.g. Lose fat while keeping strength',
          initialValue: _draft.purpose,
          maxLines: 3,
          onChanged: (v) => setState(() => _draft.purpose = v),
        ),
        const SizedBox(height: AppSpacing.lg2),
        FlowTextField(
          label: 'EXPECTED RESULT (OPTIONAL)',
          hint: 'e.g. Visible abs by the end date',
          initialValue: _draft.expectedResult,
          maxLines: 3,
          onChanged: (v) => setState(() => _draft.expectedResult = v),
        ),
      ],
    );
  }

  Widget _buildDates() {
    final latest = addDays(_today, 3 * 365);
    // At least [minFlowLengthDays] long, and — for a converted Flow — not
    // already over.
    final minEnd = addDays(_draft.start, minFlowLengthDays - 1);
    final earliestEnd = minEnd.isBefore(_today) ? _today : minEnd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('START DATE', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        DatePickerRow(
          value: _draft.start,
          firstDate: _today,
          lastDate: latest,
          onChanged: _isConverting
              ? null
              : (picked) => setState(() {
                  _draft.start = picked;
                  final shortest = addDays(picked, minFlowLengthDays - 1);
                  if (_draft.end.isBefore(shortest)) _draft.end = shortest;
                  _respreadKeepingCount();
                }),
        ),
        const SizedBox(height: AppSpacing.lg2),
        const Text('END DATE', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.lg),
        DatePickerRow(
          value: _draft.end,
          firstDate: earliestEnd,
          lastDate: addDays(latest, 365),
          onChanged: (picked) => setState(() {
            _draft.end = picked;
            _respreadKeepingCount();
          }),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          '${flowLengthDays(_draft.start, _draft.end)} days · up to '
          '${maxRevealCount(_planStart, _draft.end)} reveal date(s). '
          'The Flow completes automatically after its end date.',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.inkFaint),
        ),
      ],
    );
  }
}
