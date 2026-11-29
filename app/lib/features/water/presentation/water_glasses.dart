import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/motion.dart';

/// One glass is this much water.
const glassMl = 250;

/// Today's water as a row of glasses, filled as the day's total grows. A glass
/// is 250 ml, and the number of glasses comes from the goal, so a 2,000 ml
/// goal is eight glasses.
class WaterGlasses extends StatelessWidget {
  const WaterGlasses(this.amount, this.goal, {super.key});

  final int amount, goal;

  @override
  Widget build(BuildContext context) {
    final count = (goal / glassMl).round().clamp(4, 12);
    final full = (amount / glassMl).floor();
    final half = amount % glassMl >= glassMl / 2;
    return Semantics(
      label: context.tr('{p0} of {p1} milliliters logged', {
        'p0': amount,
        'p1': goal,
      }),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 2,
            children: [
              for (var i = 0; i < count; i++)
                AnimatedSwitcher(
                  duration: reducedMotion(context)
                      ? Duration.zero
                      : motionMedium,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: Tween(begin: .6, end: 1.0).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutBack,
                      ),
                    ),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    i < full || (i == full && half)
                        ? Icons.local_drink_rounded
                        : Icons.local_drink_outlined,
                    key: ValueKey(
                      i < full
                          ? 'full'
                          : (i == full && half ? 'half' : 'empty'),
                    ),
                    size: 26,
                    color: i < full
                        ? context.palette.blue
                        : i == full && half
                        ? context.palette.blue.withValues(alpha: .5)
                        : context.palette.muted.withValues(alpha: .45),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('{p0} of {p1} glasses', {
              'p0': full.clamp(0, count),
              'p1': count,
            }),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.palette.muted),
          ),
        ],
      ),
    );
  }
}
