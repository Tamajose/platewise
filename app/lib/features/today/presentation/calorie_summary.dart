import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../core/l10n/l10n.dart';

/// Calories left today in one card: the ring with the number in the middle,
/// then what was eaten against the target as a short ledger beside it.
class CalorieSummary extends StatelessWidget {
  const CalorieSummary(this.log, {super.key});
  final DayLog log;

  @override
  Widget build(BuildContext context) {
    final target = log.target, consumed = log.representative;
    final remaining = target == null ? null : target - consumed;
    final aboveTarget = remaining != null && remaining < 0;
    final progress = target != null && target > 0 ? consumed / target : null;
    final accent = aboveTarget
        ? context.palette.terracotta
        : context.palette.forest;
    final style = Theme.of(context).textTheme;
    final muted = style.bodySmall?.copyWith(color: context.palette.muted);
    // The ring grows with the text size, so the number and label always fit.
    final ringSize = progressRingSize(context);
    final label = target == null
        ? context.tr('kcal logged')
        : aboveTarget
        ? context.tr('kcal above target')
        : context.tr('kcal remaining');
    final ring = ProgressRing(
      progress: progress ?? 0,
      color: accent,
      size: ringSize,
      semanticLabel: progress == null
          ? null
          : context.tr('{p0} percent of target logged', {
              'p0': (progress * 100).round(),
            }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedCount(
                value: remaining?.abs() ?? consumed,
                builder: (context, shown) => Text(
                  context.number(shown),
                  style: style.displaySmall?.copyWith(color: accent),
                ),
              ),
            ),
            Text(label, textAlign: TextAlign.center, style: muted),
          ],
        ),
      ),
    );
    final ledger = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LedgerLine(
          context.tr('Eaten'),
          context.number(consumed),
          unit: context.tr('kcal'),
        ),
        const LedgerRule(),
        target == null
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  context.tr('Set a target in Settings'),
                  style: muted,
                ),
              )
            : LedgerLine(
                context.tr('Target'),
                context.number(target),
                unit: context.tr('kcal'),
              ),
        if (log.hasActivity) ...[
          const LedgerRule(),
          LedgerLine(
            context.tr('Burned'),
            context.number(log.burned),
            unit: context.tr('kcal'),
          ),
        ],
      ],
    );
    final note = log.logged
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Intake range · {p0} kcal', {
                  'p0': log.intake.label,
                }),
                style: muted,
              ),
              if (target != null)
                Text(
                  context.tr('Remaining range · {p0} kcal', {
                    'p0': log.intake.remaining(target).label,
                  }),
                  style: muted,
                ),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: context.palette.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(
                    'Estimates appear after your first confirmed meal.',
                  ),
                  style: muted,
                ),
              ),
            ],
          );
    return Surface(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.tr('Daily calorie estimate'),
              style: style.titleMedium,
            ),
          ),
          const SizedBox(height: 18),
          // Beside the ring when there is room, under it when text is large or
          // the card narrow.
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= ringSize + 200
                ? Row(
                    children: [
                      ring,
                      const SizedBox(width: 32),
                      Expanded(child: ledger),
                    ],
                  )
                : Column(children: [ring, const SizedBox(height: 18), ledger]),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: context.palette.line),
          const SizedBox(height: 14),
          note,
        ],
      ),
    );
  }
}
