import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../core/domain/maintenance.dart';
import 'settings_controller.dart';
import '../../../core/l10n/l10n.dart';

/// Estimate adult energy needs and, if the person chooses, use the result as
/// the daily target.
class EnergyScreen extends ConsumerWidget {
  const EnergyScreen({super.key});

  Future<void> apply(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
    int total,
  ) async {
    final yes = await ConfirmationSheet.ask(
      context,
      title: context.tr('Use this estimate as your target?'),
      message: context.tr(
        'Your daily target will be {p0} kcal starting today. Previous dates keep their saved targets.',
        {'p0': context.number(total)},
      ),
      action: context.tr('Confirm target'),
    );
    if (!yes || !context.mounted) return;
    final saved = await ref
        .read(energyControllerProvider.notifier)
        .applyAsTarget(profile, total);
    if (!saved || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.tr('Daily target updated'))));
    context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(overviewProvider).value?.profile;
    final state = ref.watch(energyControllerProvider);
    final controller = ref.read(energyControllerProvider.notifier);
    final inputsOn = state.eligible && !state.busy;
    return Standalone(
      title: context.tr('Energy estimate'),
      body: PageScroll(
        children: [
          PageHeading(
            context.tr('Estimate adult energy needs'),
            detail: context.tr(
              'Use your profile measurements and daily activity to estimate a maintenance range.',
            ),
          ),
          const SizedBox(height: 12),
          Surface(
            color: context.palette.sage,
            child: Text(
              context.tr(
                'This pilot supports ages 19 to 78. Skip this estimate during pregnancy or breastfeeding, with eating-disorder concerns, or when you need an individualized nutrition plan. You can keep logging meals and speak with a qualified professional.',
              ),
            ),
          ),
          CheckboxListTile(
            value: state.eligible,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.tr('The adult estimate applies to me.')),
            onChanged: state.busy
                ? null
                : (value) => controller.setEligible(value ?? false),
          ),
          const SizedBox(height: 8),
          TextField(
            enabled: inputsOn,
            keyboardType: TextInputType.number,
            onChanged: controller.setAge,
            decoration: InputDecoration(labelText: context.tr('Age in years')),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: state.activity,
            isExpanded: true,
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
            onChanged: inputsOn ? controller.setActivity : null,
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            context.tr('Calculate estimate'),
            onPressed: profile != null && state.eligible
                ? () => controller.calculate(profile)
                : null,
            busy: state.busy,
          ),
          if (state.result case final MaintenanceRange estimated) ...[
            const SizedBox(height: 13),
            MetricCard(
              label: context.tr('Estimated maintenance'),
              value: context.tr('{p0}–{p1} kcal per day', {
                'p0': context.number(estimated.low),
                'p1': context.number(estimated.high),
              }),
            ),
            const SizedBox(height: 8),
            if (targetError(((estimated.low + estimated.high) / 2).round()) ==
                    null &&
                profile != null)
              SecondaryButton(
                context.tr('Review as a daily target'),
                onPressed: state.busy
                    ? null
                    : () => apply(
                        context,
                        ref,
                        profile,
                        ((estimated.low + estimated.high) / 2).round(),
                      ),
              )
            else
              const ErrorState(targetGuidance),
          ],
          if (state.error != null) ...[
            const SizedBox(height: 8),
            ErrorState(state.error!),
          ],
          const SizedBox(height: 12),
          DisclaimerNotice(
            text: context.tr(
              'An estimate of daily energy use is approximate. PlateWise does not prescribe a deficit or provide medical advice.',
            ),
          ),
        ],
      ),
    );
  }
}
