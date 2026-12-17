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

  /// The form's own widgets, in groups: who the numbers are for, the optional
  /// daily target, and the day and language settings.
  _Parts content(BuildContext context) {
    final index = bmi(height.text, weight.text, units);
    final input = maintenanceInput;
    final range = input == null ? null : maintenanceRange(input);
    final text = Theme.of(context).textTheme;
    final setup = widget.initial == null;
    final capabilities = ref.watch(capabilitiesProvider).value;
    final heading = PageHeading(
      setup
          ? context.tr('Set up your profile')
          : context.tr('Edit your profile'),
      detail: context.tr(
        'A few details so your log uses the right units and day. A daily target is optional.',
      ),
    );
    final about = _Group(
      title: context.tr('About you'),
      children: [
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
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final heightField = TextFormField(
              controller: height,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: units == 'us'
                    ? context.tr('Height (in)')
                    : context.tr('Height (cm)'),
                errorMaxLines: 3,
              ),
              validator: (v) => context.trError(heightError(v ?? '', units)),
            );
            final weightField = TextFormField(
              controller: weight,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: units == 'us'
                    ? context.tr('Weight (lb)')
                    : context.tr('Weight (kg)'),
                errorMaxLines: 3,
              ),
              validator: (v) => context.trError(weightError(v ?? '', units)),
            );
            // Side by side when there is room, one under the other when not.
            if (box.maxWidth < 330) {
              return Column(
                children: [
                  heightField,
                  const SizedBox(height: 14),
                  weightField,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: heightField),
                const SizedBox(width: 14),
                Expanded(child: weightField),
              ],
            );
          },
        ),
        if (index != null) ...[
          const SizedBox(height: 14),
          Text(
            context.tr(
              'BMI {p0} · BMI is a screening measure and does not determine calorie needs.',
              {'p0': index.toStringAsFixed(1)},
            ),
            style: text.bodyMedium?.copyWith(color: context.palette.muted),
          ),
        ],
      ],
    );
    final activityFields = <Widget>[
      TextFormField(
        controller: age,
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: context.tr('Age in years')),
      ),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: movement,
        decoration: InputDecoration(labelText: context.tr('Activity level')),
        items: [
          for (final entry in maintenanceActivity.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(context.tr(entry.value.label)),
            ),
        ],
        onChanged: busy ? null : (value) => setState(() => movement = value),
      ),
    ];
    final showActivity = applies && setup;
    Widget targetGroupFor({required bool inlineActivity}) => _Group(
      title: context.tr('Your daily target'),
      children: [
        Surface(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'If you’re under 18, pregnant or breastfeeding, have eating-disorder concerns, or need an individualized nutrition plan, continue without a target and ask a qualified professional.',
                ),
                style: text.bodyMedium?.copyWith(color: context.palette.muted),
              ),
              Material(
                type: MaterialType.transparency,
                child: CheckboxListTile(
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
              ),
            ],
          ),
        ),
        if (showActivity) ...[
          if (inlineActivity) ...[
            const SizedBox(height: 16),
            ...activityFields,
          ],
          if (range != null) ...[
            const SizedBox(height: 14),
            Surface(
              color: context.palette.sage,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Estimated maintenance'),
                    style: text.titleMedium,
                  ),
                  Text(
                    context.tr('{p0}–{p1} kcal per day', {
                      'p0': context.number(range.low),
                      'p1': context.number(range.high),
                    }),
                    style: text.headlineSmall,
                  ),
                  Text(
                    context.tr(
                      'You can use this estimate or set your own daily target.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SecondaryButton(
                    context.tr('Use estimate'),
                    onPressed: busy ? null : () => useEstimate(range),
                  ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 16),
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
        if (!setup) ...[
          const SizedBox(height: 14),
          TextFormField(
            controller: water,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr('Water goal (ml)'),
            ),
            validator: (v) => context.trError(waterGoalError(v ?? '')),
          ),
        ],
      ],
    );
    final advanced = Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        // No divider lines above and below, and room above the first field
        // so its floating label is not cut off.
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.only(top: 14, bottom: 6),
        title: Text(context.tr('Advanced')),
        subtitle: Text(
          context.tr('Your day starts at midnight in this time zone.'),
        ),
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: zone.text,
            decoration: InputDecoration(labelText: context.tr('Time zone')),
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
          if (capabilities?.banglaText == true) ...[
            const SizedBox(height: 14),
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
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
    final notice = const DisclaimerNotice();
    final error = this.error == null ? null : ErrorState(this.error!);
    final button = PrimaryButton(
      setup ? context.tr('Continue to Today') : context.tr('Save profile'),
      onPressed: save,
      busy: busy,
    );
    return _Parts(
      heading: heading,
      about: about,
      activity: showActivity ? activityFields : const [],
      target: targetGroupFor(inlineActivity: true),
      targetWide: targetGroupFor(inlineActivity: false),
      advanced: advanced,
      notice: notice,
      error: error,
      button: button,
    );
  }

  @override
  Widget build(BuildContext context) {
    final setup = widget.initial == null;
    final p = content(context);
    final single = <Widget>[
      p.heading,
      const SizedBox(height: 28),
      p.about,
      const SizedBox(height: 30),
      p.target,
      const SizedBox(height: 22),
      p.advanced,
      const SizedBox(height: 18),
      p.notice,
      const SizedBox(height: 18),
      if (p.error != null) ...[p.error!, const SizedBox(height: 12)],
      p.button,
    ];
    return Form(
      key: formKey,
      child: LayoutBuilder(
        builder: (context, box) {
          // Setting up on a wide window: the form in two columns, so the whole
          // of it fits without scrolling. Who you are and the day settings on
          // the left, the daily target and its estimate on the right.
          if (setup && widget.header == null && box.maxWidth >= 900) {
            return CenteredScroll(
              maxWidth: 1040,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  p.heading,
                  const SizedBox(height: 32),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            p.about,
                            if (p.activity.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              ...p.activity,
                            ],
                            const SizedBox(height: 22),
                            p.advanced,
                          ],
                        ),
                      ),
                      const SizedBox(width: 48),
                      Expanded(child: p.targetWide),
                    ],
                  ),
                  const SizedBox(height: 26),
                  p.notice,
                  const SizedBox(height: 16),
                  if (p.error != null) ...[
                    p.error!,
                    const SizedBox(height: 12),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: SizedBox(width: double.infinity, child: p.button),
                    ),
                  ),
                  ...?widget.footer,
                ],
              ),
            );
          }
          return PageScroll(
            children: [...?widget.header, ...single, ...?widget.footer],
          );
        },
      ),
    );
  }
}

/// The form's pieces, so a wide window can arrange them in columns and a
/// narrow one can stack them. [target] holds the activity questions inside it;
/// [targetWide] leaves them out, to be placed in [activity] on the other side.
class _Parts {
  const _Parts({
    required this.heading,
    required this.about,
    required this.activity,
    required this.target,
    required this.targetWide,
    required this.advanced,
    required this.notice,
    required this.error,
    required this.button,
  });

  final Widget heading, about, target, targetWide, advanced, notice, button;
  final List<Widget> activity;
  final Widget? error;
}

/// A titled group of fields: a small label above, then the fields.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: context.palette.forest,
            fontWeight: FontWeight.w700,
            letterSpacing: .3,
          ),
        ),
      ),
      const SizedBox(height: 12),
      ...children,
    ],
  );
}
