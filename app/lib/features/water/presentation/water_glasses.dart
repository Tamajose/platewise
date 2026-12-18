import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/motion.dart';

/// One glass is this much water.
const glassMl = 250;

/// Today's water as a bar of segments, one per glass, filled as the day's
/// total grows. A glass is 250 ml, and the number of glasses comes from the
/// goal, so a 2,000 ml goal is eight segments. A part-filled glass shows as a
/// lighter segment once it is more than half full.
class WaterGlasses extends StatelessWidget {
  const WaterGlasses(this.amount, this.goal, {super.key});

  final int amount, goal;

  @override
  Widget build(BuildContext context) {
    final count = (goal / glassMl).round().clamp(4, 12);
    final full = (amount / glassMl).floor();
    final half = amount % glassMl >= glassMl / 2;
    final blue = context.palette.blue;
    final duration = reducedMotion(context) ? Duration.zero : motionMedium;
    return Semantics(
      label: context.tr('{p0} of {p1} milliliters logged', {
        'p0': amount,
        'p1': goal,
      }),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i != 0) const SizedBox(width: 4),
                Expanded(
                  child: AnimatedContainer(
                    key: ValueKey(
                      i < full
                          ? 'glass-full'
                          : (i == full && half ? 'glass-half' : 'glass-empty'),
                    ),
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    height: 10,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      color: i < full
                          ? blue
                          : i == full && half
                          ? blue.withValues(alpha: .5)
                          : context.palette.line,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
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
