import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/journey.dart';
import 'journey_actions.dart';

/// Shared behaviour of the three entry dialogs: an id that stays the same
/// across retries, a busy state and an inline error.
abstract class _EntryState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  final form = GlobalKey<FormState>();
  late final String entryId = ref.read(idGeneratorProvider)();
  bool busy = false;
  String? error;

  Future<String?> save();

  Future<void> submit() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final message = await save();
    if (!mounted) return;
    if (message == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        busy = false;
        error = message;
      });
    }
  }

  Widget errorText() => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            context.tr(error!),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        );

  List<Widget> buttons(String label, {Color? color}) => [
    TextButton(
      onPressed: busy ? null : () => Navigator.pop(context),
      child: Text(context.tr('Cancel')),
    ),
    PrimaryButton(label, color: color, onPressed: busy ? null : submit),
  ];
}

Future<void> askActivity(BuildContext context, {required double weightKg}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _ActivityDialog(weightKg),
    );

Future<void> askWeight(BuildContext context, {required bool us}) =>
    showDialog<void>(context: context, builder: (_) => _WeightDialog(us));

Future<void> askGoal(
  BuildContext context, {
  required JourneyGoal goal,
  required bool us,
}) => showDialog<void>(context: context, builder: (_) => _GoalDialog(goal, us));

class _ActivityDialog extends ConsumerStatefulWidget {
  const _ActivityDialog(this.weightKg);
  final double weightKg;
  @override
  ConsumerState<_ActivityDialog> createState() => _ActivityDialogState();
}

class _ActivityDialogState extends _EntryState<_ActivityDialog> {
  var kind = ActivityKind.steps;
  final steps = TextEditingController();
  final minutes = TextEditingController();
  final calories = TextEditingController();
  final label = TextEditingController();
  var caloriesTyped = false;

  @override
  void dispose() {
    steps.dispose();
    minutes.dispose();
    calories.dispose();
    label.dispose();
    super.dispose();
  }

  /// Fills in the estimate while the person has not typed their own number.
  void estimate() {
    if (caloriesTyped || kind != ActivityKind.steps) return;
    final count = parseWhole(steps.text, max: maxSteps);
    setState(
      () => calories.text = count == null
          ? ''
          : estimateStepCalories(count, widget.weightKg).toString(),
    );
  }

  @override
  Future<String?> save() => ref
      .read(journeyActionsProvider)
      .addActivity(
        ActivityEntry(
          id: entryId,
          at: DateTime.now().toUtc(),
          kind: kind,
          calories: parseWhole(calories.text, max: maxBurn)!,
          steps: kind == ActivityKind.steps
              ? parseWhole(steps.text, max: maxSteps)
              : null,
          minutes: kind == ActivityKind.workout
              ? parseWhole(minutes.text, max: maxMinutes)
              : null,
          label: kind == ActivityKind.workout && label.text.trim().isNotEmpty
              ? label.text.trim()
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Log activity')),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<ActivityKind>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: ActivityKind.steps,
                label: Text(context.tr('Steps')),
              ),
              ButtonSegment(
                value: ActivityKind.workout,
                label: Text(context.tr('Workout')),
              ),
            ],
            selected: {kind},
            onSelectionChanged: (value) => setState(() {
              kind = value.first;
              caloriesTyped = false;
              calories.clear();
              estimate();
            }),
          ),
          const SizedBox(height: 16),
          if (kind == ActivityKind.steps)
            TextFormField(
              controller: steps,
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (_) => estimate(),
              decoration: InputDecoration(
                labelText: context.tr('Steps walked'),
              ),
              validator: (v) => parseWhole(v ?? '', max: maxSteps) == null
                  ? context.tr('Enter 1–100,000 steps.')
                  : null,
            )
          else ...[
            TextFormField(
              controller: label,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: context.tr('What did you do? (optional)'),
              ),
            ),
            TextFormField(
              controller: minutes,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.tr('Minutes')),
              validator: (v) => parseWhole(v ?? '', max: maxMinutes) == null
                  ? context.tr('Enter 1–1,440 minutes.')
                  : null,
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: calories,
            keyboardType: TextInputType.number,
            onChanged: (_) => caloriesTyped = true,
            decoration: InputDecoration(
              labelText: context.tr('Calories burned (kcal)'),
              helperText: kind == ActivityKind.steps
                  ? context.tr(
                      'An estimate from your weight. Change it if you know better.',
                    )
                  : context.tr('Use the number from your watch or machine.'),
              helperMaxLines: 3,
            ),
            validator: (v) => parseWhole(v ?? '', max: maxBurn) == null
                ? context.tr('Enter 1–10,000 kcal.')
                : null,
          ),
          errorText(),
        ],
      ),
    ),
    actions: buttons(context.tr('Save activity'), color: context.palette.burn),
  );
}

class _WeightDialog extends ConsumerStatefulWidget {
  const _WeightDialog(this.us);
  final bool us;
  @override
  ConsumerState<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends _EntryState<_WeightDialog> {
  final weight = TextEditingController();

  @override
  void dispose() {
    weight.dispose();
    super.dispose();
  }

  @override
  Future<String?> save() => ref
      .read(journeyActionsProvider)
      .addWeight(
        WeightEntry(
          entryId,
          DateTime.now().toUtc(),
          parseWeightKg(weight.text, us: widget.us)!,
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Log weight')),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: weight,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onFieldSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: widget.us
                  ? context.tr('Weight (lb)')
                  : context.tr('Weight (kg)'),
            ),
            validator: (v) => parseWeightKg(v ?? '', us: widget.us) == null
                ? context.tr('Enter a weight between 30 and 350 kg.')
                : null,
          ),
          errorText(),
        ],
      ),
    ),
    actions: buttons(context.tr('Save weight')),
  );
}

class _GoalDialog extends ConsumerStatefulWidget {
  const _GoalDialog(this.goal, this.us);
  final JourneyGoal goal;
  final bool us;
  @override
  ConsumerState<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends _EntryState<_GoalDialog> {
  late final weight = TextEditingController(
    text: widget.goal.weightKg == null
        ? ''
        : displayWeight(
            widget.goal.weightKg!,
            us: widget.us,
          ).toStringAsFixed(1),
  );
  late final burn = TextEditingController(
    text: widget.goal.dailyBurn?.toString() ?? '',
  );

  @override
  void dispose() {
    weight.dispose();
    burn.dispose();
    super.dispose();
  }

  @override
  Future<String?> save() => ref
      .read(journeyActionsProvider)
      .setGoal(
        JourneyGoal(
          weightKg: weight.text.trim().isEmpty
              ? null
              : parseWeightKg(weight.text, us: widget.us),
          dailyBurn: burn.text.trim().isEmpty
              ? null
              : parseWhole(burn.text, min: 50, max: 5000),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Your goals')),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'Both are optional. PlateWise never suggests a goal; these are yours.',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: widget.us
                  ? context.tr('Goal weight (lb)')
                  : context.tr('Goal weight (kg)'),
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ||
                    parseWeightKg(v!, us: widget.us) != null
                ? null
                : context.tr('Enter a weight between 30 and 350 kg.'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: burn,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr('Daily burn goal (kcal)'),
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ||
                    parseWhole(v!, min: 50, max: 5000) != null
                ? null
                : context.tr('Enter 50–5,000 kcal.'),
          ),
          errorText(),
        ],
      ),
    ),
    actions: buttons(context.tr('Save goals')),
  );
}
