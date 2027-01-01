import 'package:design/widgets/content_width.dart';
import 'package:design/widgets/pill_tabs.dart';
import 'package:design/widgets/user_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/grams.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/crash_reporting.dart';
import 'package:protein_calculator/core/domain/day_slot.dart';
import 'package:protein_calculator/core/domain/goal_assist.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/core/router.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/goal_field.dart';
import 'package:protein_calculator/core/widgets/locale_name.dart';
import 'package:protein_calculator/core/widgets/notched_slider.dart';
import 'package:protein_calculator/core/widgets/shaker.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// How the goal is given on the first launch.
enum _GoalMode { direct, assisted }

/// First launch screen: asks for the daily protein goal, typed or worked out
/// from the weight, the activity and the aim.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _controller = TextEditingController();
  final _weightController = TextEditingController();
  final _weightFocus = FocusNode();
  final _weightKey = GlobalKey();
  bool _showError = false;
  bool _showWeightError = false;
  bool _saving = false;
  _GoalMode _mode = _GoalMode.direct;
  ActivityLevel _activity = ActivityLevel.moderate;
  BodyGoal _aim = BodyGoal.stayFit;

  /// Crash reports are off until the user checks the box.
  bool _crashReports = false;

  @override
  void initState() {
    super.initState();
    // A weight too low shows its error once the field is left.
    _weightFocus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _weightController.dispose();
    _weightFocus.dispose();
    super.dispose();
  }

  /// Weight typed, once valid.
  int? get _weight {
    final weight = int.tryParse(_weightController.text);
    return weight != null && isValidAssistWeight(weight) ? weight : null;
  }

  /// Whether the weight typed can no longer be valid: above the highest, or
  /// below the lowest once the field is left ("20" may still become "200").
  bool get _weightOutOfRange {
    final weight = int.tryParse(_weightController.text);
    if (weight == null || isValidAssistWeight(weight)) return false;
    return weight > maxAssistWeight || !_weightFocus.hasFocus;
  }

  /// Goal worked out, once the weight is valid.
  SuggestedGoal? get _suggested => switch (_weight) {
    final weight? => suggestGoal(
      weightKg: weight,
      activity: _activity,
      goal: _aim,
    ),
    null => null,
  };

  void _setMode(_GoalMode mode) {
    if (mode == _mode) return;
    final suggested = _suggested;
    setState(() {
      // The goal worked out becomes the one typed, to adjust it.
      if (mode == _GoalMode.direct && suggested != null) {
        _controller.text = suggested.grams.round().toString();
        _showError = false;
      }
      _showWeightError = false;
      _mode = mode;
    });
  }

  Future<void> _save() async {
    final double goal;
    if (_mode == _GoalMode.assisted) {
      final suggested = _suggested;
      if (suggested == null) {
        setState(() => _showWeightError = true);
        // Brings the field and its error back on screen, wherever the page
        // was scrolled to.
        _weightFocus.requestFocus();
        if (_weightKey.currentContext case final field?) {
          await Scrollable.ensureVisible(
            field,
            duration: const Duration(milliseconds: 250),
          );
        }
        return;
      }
      goal = suggested.grams;
    } else {
      final typed = parseDailyGoal(_controller.text);
      if (typed == null) {
        setState(() => _showError = true);
        return;
      }
      goal = typed;
    }
    final messenger = ScaffoldMessenger.of(context);
    final shared = SharedLocalizations.of(context);
    setState(() => _saving = true);
    final settings = ref.read(databaseProvider).settingsDao;
    final saved = await runUserAction(messenger, shared, () async {
      await settings.setDailyGoal(goal, now: ref.read(clockProvider)());
      if (crashReportingAvailable) {
        await settings.setCrashReports(_crashReports);
      }
      return true;
    });
    if (saved == null) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (crashReportingAvailable) await setCrashReporting(_crashReports);
    if (mounted) context.go(AppRoutes.today);
  }

  /// Top of the shaker graduations on this screen, the same in both modes.
  static const _shakerMax = maxAssistedGoal;
  static const _shakerWidth = 96.0;

  /// Goal being typed, as grams for the shaker (0 while invalid).
  double get _typedGoal =>
      (int.tryParse(_controller.text.trim()) ?? 0).toDouble();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: ContentWidth(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PillTabs(
                  labels: {
                    _GoalMode.direct: l10n.onboardingModeDirect,
                    _GoalMode.assisted: l10n.onboardingModeAssisted,
                  },
                  selected: _mode,
                  onChanged: _setMode,
                ),
                const SizedBox(height: 22),
                if (_mode == _GoalMode.assisted)
                  _AssistedGoal(
                    weightController: _weightController,
                    weightFocus: _weightFocus,
                    weightKey: _weightKey,
                    weightError: _showWeightError || _weightOutOfRange,
                    activity: _activity,
                    aim: _aim,
                    suggested: _suggested,
                    onWeightChanged: () =>
                        setState(() => _showWeightError = false),
                    onActivityChanged: (activity) =>
                        setState(() => _activity = activity),
                    onAimChanged: (aim) => setState(() => _aim = aim),
                  )
                else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        // On two lines, the last word below, to stand beside
                        // the shaker, lined up with the top of its handle.
                        child: Padding(
                          padding: EdgeInsets.only(
                            top:
                                _shakerWidth /
                                Shaker.aspectRatio *
                                Shaker.topInset,
                          ),
                          child: Text(
                            l10n.onboardingTitle.replaceFirst(
                              RegExp(r' (?=\S+$)'),
                              '\n',
                            ),
                            style: textTheme.headlineSmall!.copyWith(
                              fontSize: 30,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Fills up to the typed goal, on fixed graduations from
                      // 0 to 200 g; above, it stays full.
                      SizedBox(
                        width: _shakerWidth,
                        child: Shaker(
                          layers: [
                            if (_typedGoal > 0)
                              ShakerLayer(
                                grams: _typedGoal,
                                slot: DaySlot.afternoon,
                              ),
                          ],
                          goal: _typedGoal,
                          maxGrams: _shakerMax,
                          showGoalLine: false,
                          semanticLabel: '',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.onboardingBody,
                    style: textTheme.bodyLarge!.copyWith(
                      color: AppColors.of(context).textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  GoalField(
                    controller: _controller,
                    autofocus: true,
                    showError: _showError,
                    onChanged: (_) => setState(() => _showError = false),
                    onSubmitted: (_) => _save(),
                  ),
                ],
                if (crashReportingAvailable) ...[
                  const SizedBox(height: 18),
                  _CrashReportsChoice(
                    value: _crashReports,
                    onChanged: (value) => setState(() => _crashReports = value),
                  ),
                ],
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(l10n.onboardingStart),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Worked out goal: weight, activity and aim in one block, then the goal
/// and its sources.
class _AssistedGoal extends StatelessWidget {
  const _AssistedGoal({
    required this.weightController,
    required this.weightFocus,
    required this.weightKey,
    required this.weightError,
    required this.activity,
    required this.aim,
    required this.suggested,
    required this.onWeightChanged,
    required this.onActivityChanged,
    required this.onAimChanged,
  });

  final TextEditingController weightController;
  final FocusNode weightFocus;
  final GlobalKey weightKey;

  /// Shows the range of the weights accepted in place of the note.
  final bool weightError;
  final ActivityLevel activity;
  final BodyGoal aim;

  /// Goal worked out, once the weight is valid.
  final SuggestedGoal? suggested;
  final VoidCallback onWeightChanged;
  final ValueChanged<ActivityLevel> onActivityChanged;
  final ValueChanged<BodyGoal> onAimChanged;

  /// Width of the shaker between the two sliders, and space on each side.
  static const _shakerWidth = 64.0;
  static const _shakerGap = 8.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final locale = context.localeName;
    final suggested = this.suggested;
    final grams = suggested?.grams ?? 0;
    final headingStyle = textTheme.titleMedium!.copyWith(fontSize: 16);
    final noteStyle = textTheme.bodySmall!.copyWith(
      color: colors.textSecondary,
    );
    final activityLabels = [
      l10n.activityLow,
      l10n.activityModerate,
      l10n.activityHigh,
      l10n.activityVeryHigh,
    ];
    final activityHints = [
      l10n.activityLowHint,
      l10n.activityModerateHint,
      l10n.activityHighHint,
      l10n.activityVeryHighHint,
    ];
    final aimLabels = [
      l10n.aimStayFit,
      l10n.aimLoseFat,
      l10n.aimRecomposition,
      l10n.aimBuildMuscle,
    ];
    final weightNote = weightError
        ? l10n.onboardingWeightInvalid(
            minAssistWeight.toString(),
            maxAssistWeight.toString(),
          )
        : l10n.onboardingWeightHint;

    final profile = _Section(
      children: [
        _WeightField(
          key: weightKey,
          controller: weightController,
          focusNode: weightFocus,
          title: l10n.onboardingWeight,
          note: weightNote,
          onChanged: onWeightChanged,
        ),
        const SizedBox(height: 10),
        // Read with the field, which a screen reader announces with it.
        ExcludeSemantics(
          child: Text(
            weightNote,
            style: weightError
                ? noteStyle.copyWith(
                    color: colors.accentText,
                    fontWeight: FontWeight.w500,
                  )
                : noteStyle,
          ),
        ),
        const SizedBox(height: 16),
        Divider(height: 1, color: colors.divider),
        const SizedBox(height: 16),
        // The sliders say their own names to a screen reader.
        ExcludeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Text(l10n.onboardingActivity, style: headingStyle),
              ),
              Expanded(
                child: Text(
                  l10n.onboardingAim,
                  textAlign: TextAlign.right,
                  style: headingStyle,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final sliderWidth =
                (constraints.maxWidth - _shakerWidth - 2 * _shakerGap) / 2;
            return SizedBox(
              // Tall enough for every label, and never shorter than the
              // shaker.
              height: [
                _shakerWidth / Shaker.aspectRatio,
                NotchedSlider.heightFor(context, activityLabels, sliderWidth),
                NotchedSlider.heightFor(context, aimLabels, sliderWidth),
              ].reduce((a, b) => a > b ? a : b),
              child: Row(
                children: [
                  Expanded(
                    child: NotchedSlider(
                      labels: activityLabels,
                      semanticValues: [
                        for (final (index, label) in activityLabels.indexed)
                          '$label, ${activityHints[index]}',
                      ],
                      selected: activity.index,
                      semanticLabel: l10n.onboardingActivity,
                      filled: true,
                      labelsOnLeft: true,
                      onChanged: (index) =>
                          onActivityChanged(ActivityLevel.values[index]),
                    ),
                  ),
                  const SizedBox(width: _shakerGap),
                  SizedBox(
                    width: _shakerWidth,
                    child: Center(
                      child: Shaker(
                        layers: [
                          if (grams > 0)
                            ShakerLayer(grams: grams, slot: DaySlot.afternoon),
                        ],
                        goal: grams,
                        maxGrams: maxAssistedGoal,
                        showGoalLine: false,
                        semanticLabel: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: _shakerGap),
                  Expanded(
                    child: NotchedSlider(
                      labels: aimLabels,
                      selected: aim.index,
                      semanticLabel: l10n.onboardingAim,
                      onChanged: (index) =>
                          onAimChanged(BodyGoal.values[index]),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        _Note(
          icon: LucideIcons.calendarDays,
          text: l10n.activityHintLine(
            activityLabels[activity.index],
            activityHints[activity.index],
          ),
        ),
      ],
    );

    // Announced again by a screen reader each time a slider changes it.
    final result = Semantics(
      liveRegion: true,
      child: _Section(
        children: [
          if (suggested == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                l10n.onboardingNoWeight,
                textAlign: TextAlign.center,
                style: textTheme.titleLarge!.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            )
          else ...[
            Text(
              l10n.grams(formatGrams(suggested.grams, locale)),
              textAlign: TextAlign.center,
              style: textTheme.displayLarge!.copyWith(
                fontSize: 48,
                color: colors.accentText,
              ),
            ),
            Text(
              (suggested.capped
                  ? l10n.onboardingPerKiloCapped
                  : l10n.onboardingPerKilo)(
                NumberFormat('0.0', locale).format(suggested.perKilo),
              ),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium!.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          if (needsResistanceTraining(activity, aim)) ...[
            const SizedBox(height: 14),
            _Note(
              icon: LucideIcons.dumbbell,
              text: l10n.onboardingTrainingNeeded,
              emphasized: true,
            ),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.onboardingTitle,
          style: textTheme.headlineSmall!.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 16),
        profile,
        const SizedBox(height: 12),
        result,
        const SizedBox(height: 12),
        Text(
          l10n.onboardingSources,
          textAlign: TextAlign.center,
          style: noteStyle.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}

/// Weight in whole kilos, beside its [title], or below it when the text is
/// so large that both no longer fit on a line.
class _WeightField extends StatelessWidget {
  const _WeightField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.title,
    required this.note,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String title;

  /// Note or error shown under the field, read with it.
  final String note;
  final VoidCallback onChanged;

  /// Shortest width left to the title beside the field.
  static const _minTitleWidth = 96.0;

  /// Largest text size of the weight, already written large.
  static const _maxTextScale = 1.5;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _maxTextScale);
    final style = textTheme.displayLarge!.copyWith(fontSize: 40);
    final suffixStyle = textTheme.titleMedium!.copyWith(
      fontSize: 18,
      color: colors.textSecondary,
    );
    double widthOf(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // Room for three digits and the unit, whatever the text size.
    final fieldWidth = [
      124.0,
      widthOf('888', style) + widthOf(l10n.kilogramsUnit, suffixStyle) + 24,
    ].reduce((a, b) => a > b ? a : b);
    final underline = UnderlineInputBorder(
      borderSide: BorderSide(color: colors.accent, width: 2),
    );
    final field = SizedBox(
      width: fieldWidth,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: Semantics(
          label: title,
          hint: note,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: true,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            textInputAction: TextInputAction.done,
            onChanged: (_) => onChanged(),
            style: style,
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              // An example, not a value: a screen reader says the title.
              hintText: '75',
              hintStyle: style.copyWith(
                color: colors.textSecondary.withValues(alpha: 0.4),
              ),
              suffixText: l10n.kilogramsUnit,
              suffixStyle: suffixStyle,
              enabledBorder: underline,
              focusedBorder: underline,
            ),
          ),
        ),
      ),
    );
    final heading = ExcludeSemantics(
      child: Text(title, style: textTheme.titleMedium!.copyWith(fontSize: 16)),
    );

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth - fieldWidth >= _minTitleWidth
          ? Row(
              children: [
                Expanded(child: heading),
                field,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [heading, const SizedBox(height: 6), field],
            ),
    );
  }
}

class _CrashReportsChoice extends StatelessWidget {
  const _CrashReportsChoice({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final titleStyle = textTheme.bodyLarge!;
    // Height of the first line of the title, so the box can be centered on
    // it whatever the text size chosen on the phone.
    final line = TextPainter(
      text: TextSpan(text: l10n.onboardingCrashReports, style: titleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final lineHeight = line.height;
    line.dispose();

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The box itself sits on the left edge, like the other fields:
            // its larger tap area overflows, the whole row being tappable.
            SizedBox(
              width: 18,
              height: lineHeight,
              child: Center(
                child: SizedBox.square(
                  dimension: 18,
                  child: OverflowBox(
                    maxWidth: 40,
                    maxHeight: 40,
                    child: Checkbox(
                      value: value,
                      onChanged: (checked) => onChanged(checked ?? false),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.onboardingCrashReports, style: titleStyle),
                  const SizedBox(height: 2),
                  Text(
                    l10n.onboardingCrashReportsHint,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Block of the worked out goal (the profile, the result), on the surface
/// color like the cards of the menu.
class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.of(context).surface,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// Line at the bottom of a block, set apart by a rule, with its icon.
class _Note extends StatelessWidget {
  const _Note({
    required this.icon,
    required this.text,
    this.emphasized = false,
  });

  final IconData icon;
  final String text;

  /// In the text color, the icon in the accent, for advice to read.
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall!.copyWith(
      color: emphasized ? colors.text : colors.textSecondary,
      height: 1.4,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, color: colors.divider),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 16,
              color: emphasized ? colors.accentText : colors.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: style)),
          ],
        ),
      ],
    );
  }
}
