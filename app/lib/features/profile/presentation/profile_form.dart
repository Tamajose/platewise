import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/maintenance.dart';
import '../../../core/domain/number_input.dart';
import '../../../core/domain/profile.dart';
import '../../../core/domain/target_policy.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/profile_rules.dart';
import 'profile_actions.dart';
import '../../../core/l10n/l10n.dart';

/// Units, body measurements, local day, optional target and water goal. Used to
/// set up a new profile and to edit an existing one.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({
    super.key,
    this.initial,
    required this.onSaved,
    this.header,
    this.footer,
  });

  /// The profile being edited, or null when setting one up.
  final Profile? initial;

  /// Called after the profile was saved.
  final VoidCallback onSaved;

  /// Widgets shown above the form, such as the account card.
  final List<Widget>? header;

  /// Widgets shown below the save button, such as a cancel button.
  final List<Widget>? footer;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController height, weight, target, zone, water;
  final age = TextEditingController();
  late String units, language;
  bool applies = false, busy = false;
  String? error, movement;

  MaintenanceInput? get maintenanceInput {
    final years = int.tryParse(toAsciiDigits(age.text.trim()));
    if (!applies ||
        years == null ||
        years < 19 ||
        years > 78 ||
        movement == null ||
        heightError(height.text, units) != null ||
        weightError(weight.text, units) != null) {
      return null;
    }
    return (
      height: heightCm(height.text, units)!,
      weight: weightKg(weight.text, units)!,
      age: years,
      movement: movement!,
    );
  }

  void useEstimate(MaintenanceRange range) {
    target.text = ((range.low + range.high) / 2)
        .round()
        .clamp(targetMinimum, targetMaximum)
        .toString();
  }

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    units = p?.units ?? 'metric';
    language = p?.language ?? 'en';
    height = TextEditingController(text: p?.displayHeight.toStringAsFixed(1));
    weight = TextEditingController(text: p?.displayWeight.toStringAsFixed(1));
    target = TextEditingController(text: p?.target?.toString());
    zone = TextEditingController(text: p?.zone ?? 'Asia/Dhaka');
    water = TextEditingController(text: (p?.waterGoal ?? 2000).toString());
    applies = p?.target != null;
  }

  @override
  void dispose() {
    age.dispose();
    height.dispose();
    weight.dispose();
    target.dispose();
    zone.dispose();
    water.dispose();
    super.dispose();
  }

  void changeUnits(String next) {
    if (units == next) return;
    setState(() {
      height.text = convertHeight(height.text, units, next);
      weight.text = convertWeight(weight.text, units, next);
      units = next;
    });
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    final message = await ref
        .read(profileActionsProvider)
        .save(
          ProfileInput(
            units: units,
            height: height.text,
            weight: weight.text,
            target: target.text,
            zone: zone.text,
            language: language,
            waterGoal: water.text,
            targetConfirmed: applies,
            correctionConsent: widget.initial?.correctionConsent ?? false,
          ),
        );
    if (!mounted) return;
    setState(() {
      busy = false;
      error = message;
    });
    if (message == null) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final index = bmi(height.text, weight.text, units);
    final input = maintenanceInput;
    final range = input == null ? null : maintenanceRange(input);
    return Form(
      key: formKey,
      child: PageScroll(
        children: [
          ...?widget.header,
          PageHeading(
            widget.initial == null
                ? context.tr('Set up your profile')
                : context.tr('Edit your profile'),
            detail: context.tr(
              'Choose the units and local day for your log. You can add a daily target if it suits you.',
            ),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: units,
            decoration: InputDecoration(
              labelText: context.tr('Measurement units'),
            ),
            items: [
              DropdownMenuItem(
                value: 'metric',
                child: Text(context.tr('Metric · cm / kg')),
              ),
              DropdownMenuItem(
                value: 'us',
                child: Text(context.tr('US · in / lb')),
              ),
            ],
            onChanged: busy ? null : (v) => changeUnits(v!),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: height,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: units == 'us'
                  ? context.tr('Height (in)')
                  : context.tr('Height (cm)'),
            ),
            validator: (v) => context.trError(heightError(v ?? '', units)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: weight,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: units == 'us'
                  ? context.tr('Weight (lb)')
                  : context.tr('Weight (kg)'),
            ),
            validator: (v) => context.trError(weightError(v ?? '', units)),
          ),
          if (index != null) ...[
            const SizedBox(height: 12),
            Surface(
              child: Text(
                context.tr(
                  'BMI {p0} · BMI is a screening measure and does not determine calorie needs.',
                  {'p0': index.toStringAsFixed(1)},
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(context.tr('Advanced')),
              subtitle: Text(
                context.tr('Your day starts at midnight in this time zone.'),
              ),
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: zone.text,
                  decoration: InputDecoration(
                    labelText: context.tr('Time zone'),
                  ),
                  items: [
                    for (final choice in timeZoneChoices(zone.text))
                      DropdownMenuItem(
                        value: choice.$1,
                        child: Text(context.tr(choice.$2)),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => setState(() => zone.text = value!),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'If you’re under 18, pregnant or breastfeeding, have eating-disorder concerns, or need an individualized nutrition plan, continue without a target and ask a qualified professional.',
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: applies,
            onChanged: busy
                ? null
                : (v) => setState(() => applies = v ?? false),
            title: Text(
              context.tr('Adult target-setting is appropriate for me.'),
            ),
          ),
          if (applies && widget.initial == null) ...[
            const SizedBox(height: 14),
            SectionTitle(context.tr('Your activity')),
            const SizedBox(height: 8),
            TextFormField(
              controller: age,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.tr('Age in years'),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: movement,
              decoration: InputDecoration(
                labelText: context.tr('Activity level'),
              ),
              items: [
                for (final entry in maintenanceActivity.entries)
                  DropdownMenuItem(
                    value: entry.key,
                    child: Text(context.tr(entry.value.label)),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() => movement = value),
            ),
            const SizedBox(height: 12),
            if (range != null)
              Surface(
                color: context.palette.sage,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Estimated maintenance'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      context.tr('{p0}–{p1} kcal per day', {
                        'p0': context.number(range.low),
                        'p1': context.number(range.high),
                      }),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      context.tr(
                        'You can use this estimate or set your own daily target.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      context.tr('Use estimate'),
                      onPressed: busy ? null : () => useEstimate(range),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: target,
            enabled: !busy,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr('Daily target (kcal, optional)'),
              errorMaxLines: 5,
            ),
            validator: (v) => context.trError(targetFieldError(v ?? '')),
          ),
          if (widget.initial != null) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: water,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: context.tr('Water goal (ml)'),
              ),
              validator: (v) => context.trError(waterGoalError(v ?? '')),
            ),
          ],
          const SizedBox(height: 14),
          if (ref.watch(capabilitiesProvider).value?.banglaText == true) ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: language,
              decoration: InputDecoration(
                labelText: context.tr('Preferred analysis language'),
              ),
              items: [
                DropdownMenuItem(
                  value: 'en',
                  child: Text(context.tr('English')),
                ),
                DropdownMenuItem(
                  value: 'bn',
                  child: Text(context.tr('Bangla')),
                ),
              ],
              onChanged: busy ? null : (v) => setState(() => language = v!),
            ),
            const SizedBox(height: 8),
          ],
          const DisclaimerNotice(),
          const SizedBox(height: 16),
          if (error != null) ...[
            ErrorState(error!),
            const SizedBox(height: 10),
          ],
          PrimaryButton(
            widget.initial == null
                ? context.tr('Continue to Today')
                : context.tr('Save profile'),
            onPressed: save,
            busy: busy,
          ),
          ...?widget.footer,
        ],
      ),
    );
  }
}
