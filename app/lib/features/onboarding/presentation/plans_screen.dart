import 'package:material_ui/material_ui.dart';

import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../core/l10n/l10n.dart';

/// The plans planned for a later release. Nothing is charged today.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context) => Standalone(
    title: context.tr('Plans'),
    body: PageScroll(
      maxWidth: 1080,
      children: [
        PageHeading(
          context.tr('Plans'),
          detail: context.tr(
            'Planned for a later release. Nothing is charged today.',
          ),
        ),
        const SizedBox(height: 18),
        const PlanCards(),
      ],
    ),
  );
}

class PlanCards extends StatelessWidget {
  const PlanCards({super.key});

  static const plans = [
    (
      'Free',
      0,
      [
        '2 food photo scans',
        'Manual food and calorie logging',
        'Daily calorie estimate',
      ],
    ),
    (
      'Plus',
      100,
      [
        '4 food photo scans',
        'Food and water logging',
        'Weekly progress charts',
      ],
    ),
    (
      'Premium',
      500,
      [
        'Unlimited food photo scans',
        'Unlimited menu scans',
        'Compare menu dishes',
        'Weekly progress and CSV export',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) {
        final cards = [
          for (final (name, price, features) in plans)
            Surface(
              color: name == 'Plus' ? context.palette.sage : null,
              border: name == 'Plus'
                  ? context.palette.forest.withValues(alpha: .6)
                  : null,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(name),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 5,
                    children: [
                      Text(
                        '৳${context.number(price)}',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      Text(
                        context.tr('per month'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  for (final feature in features)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: context.palette.forest,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(context.tr(feature))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ];
        if (size.maxWidth < 750 ||
            MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: cards,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [for (final card in cards) Expanded(child: card)],
          ),
        );
      },
    );
  }
}
