import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import '../weekly/progress_models.dart';

class EnergyScreen extends ConsumerStatefulWidget {
  const EnergyScreen({super.key});
  @override
  ConsumerState<EnergyScreen> createState() => _EnergyScreenState();
}

class _EnergyScreenState extends ConsumerState<EnergyScreen> {
  final age = TextEditingController();
  String? coefficient, activity, error;
  EnergyEstimate? result;
  bool eligible = false, busy = false;
  @override
  void dispose() {
    age.dispose();
    super.dispose();
  }

  Future<void> calculate(Profile profile) async {
    final years = int.tryParse(age.text.trim());
    if (!eligible ||
        years == null ||
        years < 19 ||
        years > 78 ||
        coefficient == null ||
        activity == null) {
      setState(
        () => error = 'Confirm eligibility, enter an age from 19 to 78, and choose both settings.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final next = await ref
          .read(repositoryProvider)
          .estimateEnergy(profile, years, coefficient!, activity!);
      if (mounted) setState(() => result = next);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> apply(Profile profile, int total) async {
    final success = await ConfirmationSheet.ask(
      context,
      title: 'Use this estimate as your target?',
      message:
          'Your daily target will be ${number(total)} kcal starting today. Previous dates keep their saved targets.',
      action: 'Confirm target',
    );
    if (!success || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .saveProfile(
            Profile(
              height: profile.height,
              weight: profile.weight,
              target: total,
              waterGoal: profile.waterGoal,
              zone: profile.zone,
              units: profile.units,
              language: profile.language,
              correctionConsent: profile.correctionConsent,
            ),
            targetConfirmed: true,
          );
      if (mounted) {
        ref.invalidate(overviewProvider);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Daily target updated')));
        context.pop();
      }
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(overviewProvider).value?.profile;
    return Standalone(
      title: 'Energy estimate',
      body: PageScroll(
        children: [
          const PageHeading(
            'Estimate adult energy needs',
            detail: 'Use your profile height and weight with the Mifflin–St Jeor equation. You decide whether to use the result.',
          ),
          const SizedBox(height: 12),
          const Surface(
            color: PlateColors.sage,
            child: Text(
              'This pilot supports ages 19 to 78. Skip this estimate during pregnancy or breastfeeding, with eating-disorder concerns, or when you need an individualized nutrition plan. You can keep logging meals and speak with a qualified professional.',
            ),
          ),
          CheckboxListTile(
            value: eligible,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('The adult estimate applies to me.'),
            onChanged: busy
                ? null
                : (value) => setState(() {
                    eligible = value ?? false;
                    result = null;
                  }),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: age,
            enabled: eligible && !busy,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() => result = null),
            decoration: const InputDecoration(labelText: 'Age in years'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: coefficient,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Calculation group'),
            items: const [
              DropdownMenuItem(
                value: 'plus_5',
                child: Text('Male study group (+5)'),
              ),
              DropdownMenuItem(
                value: 'minus_161',
                child: Text('Female study group (−161)'),
              ),
            ],
            onChanged: eligible && !busy
                ? (v) => setState(() {
                    coefficient = v;
                    result = null;
                  })
                : null,
          ),
          const SizedBox(height: 5),
          const Text(
            'The original study used two group constants. Choose the relevant one or skip the estimate.',
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: activity,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Typical activity'),
            items: const [
              DropdownMenuItem(value: 'low', child: Text('Mostly seated')),
              DropdownMenuItem(
                value: 'some',
                child: Text('Some daily movement'),
              ),
              DropdownMenuItem(
                value: 'regular',
                child: Text('Regular moderate activity'),
              ),
            ],
            onChanged: eligible && !busy
                ? (v) => setState(() {
                    activity = v;
                    result = null;
                  })
                : null,
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            'Calculate estimate',
            onPressed: profile != null && eligible
                ? () => calculate(profile)
                : null,
            busy: busy,
          ),
          if (result case final EnergyEstimate estimated) ...[
            const SizedBox(height: 13),
            MetricCard(
              label: 'Estimated daily energy use',
              value: '${number(estimated.total)} kcal',
              detail:
                  'Estimated resting energy ${number(estimated.resting)} kcal × activity ${estimated.multiplier}. Activity multipliers are approximations.',
            ),
            const SizedBox(height: 8),
            if (estimated.canApply && profile != null)
              SecondaryButton(
                'Review as a daily target',
                onPressed: busy ? null : () => apply(profile, estimated.total),
              )
            else
              const ErrorState(targetGuidance),
          ],
          if (error != null) ...[const SizedBox(height: 8), ErrorState(error!)],
          const SizedBox(height: 12),
          const DisclaimerNotice(
            text: 'An estimate of daily energy use is approximate. PlateWise does not prescribe a deficit or provide medical advice.',
          ),
        ],
      ),
    );
  }
}
