import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';

/// The saved profile, read only: targets first, then body measures.
class ProfileDetails extends StatelessWidget {
  const ProfileDetails(this.profile, {super.key});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final imperial = profile.units == 'us';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Stat(
                context.tr('Daily target'),
                profile.target == null
                    ? context.tr('Not set')
                    : context.tr('{p0} kcal', {
                        'p0': context.number(profile.target!),
                      }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Stat(
                context.tr('Water goal'),
                context.tr('{p0} ml', {
                  'p0': context.number(profile.waterGoal),
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Surface(
          child: Column(
            children: [
              _Row(
                context.tr('Height'),
                imperial
                    ? context.tr('{p0} in', {
                        'p0': profile.displayHeight.toStringAsFixed(1),
                      })
                    : context.tr('{p0} cm', {
                        'p0': profile.displayHeight.toStringAsFixed(0),
                      }),
              ),
              _Row(
                context.tr('Weight'),
                imperial
                    ? context.tr('{p0} lb', {
                        'p0': profile.displayWeight.toStringAsFixed(1),
                      })
                    : context.tr('{p0} kg', {
                        'p0': profile.displayWeight.toStringAsFixed(1),
                      }),
              ),
              _Row(
                context.tr('BMI'),
                context.tr('{p0} · screening only', {
                  'p0': profile.bmi.toStringAsFixed(1),
                }),
              ),
              _Row(context.tr('Units'), imperial ? 'US' : context.tr('Metric')),
              _Row(context.tr('Time zone'), profile.zone, last: true),
            ],
          ),
        ),
        const SizedBox(height: 14),
        DisclaimerNotice(
          text: context.tr(
            'BMI is a screening measure. PlateWise does not give medical advice.',
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleLarge),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.last = false});
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.palette.muted),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
      ],
    ),
  );
}
