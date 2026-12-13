import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../core/l10n/l10n.dart';

/// Calories left today as one ring: the number in the middle, the label under
/// it, and what was logged against the target below.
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
    final ringSize =
        176 * MediaQuery.textScalerOf(context).scale(14).clamp(14, 24) / 14;
    final label = target == null
        ? context.tr('kcal logged')
        : aboveTarget
        ? context.tr('kcal above target')
        : context.tr('kcal remaining');
    final ring = Semantics(
      label: progress == null
          ? null
          : context.tr('{p0} percent of target logged', {
              'p0': (progress * 100).round(),
            }),
      child: SizedBox.square(
        dimension: ringSize,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: (progress ?? 0).clamp(0, 1).toDouble()),
          duration: reducedMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: const Cubic(0.23, 1, 0.32, 1),
          builder: (context, value, child) => CustomPaint(
            painter: _RingPainter(
              value: value,
              color: accent,
              track: context.palette.line,
            ),
            child: child,
          ),
          child: Center(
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
          ),
        ),
      ),
    );
    final stats = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Stat(context.tr('Eaten'), context.number(consumed)),
        const SizedBox(height: 14),
        target == null
            ? Text(context.tr('Set a target in Settings'), style: muted)
            : _Stat(context.tr('Target'), context.number(target)),
      ],
    );
    final ranges = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          log.logged
              ? context.tr('Intake range · {p0} kcal', {'p0': log.intake.label})
              : context.tr('Estimates appear after your first confirmed meal.'),
          style: muted,
        ),
        if (target != null && log.logged)
          Text(
            context.tr('Remaining range · {p0} kcal', {
              'p0': log.intake.remaining(target).label,
            }),
            style: muted,
          ),
      ],
    );
    // No card: the ring is the page's focus and needs no container. Beside the
    // ring when there is room, under it when text is large or the screen narrow.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('Daily calorie estimate'),
          style: style.bodyMedium?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= ringSize + 150
              ? Row(
                  children: [
                    ring,
                    const SizedBox(width: 28),
                    Expanded(child: stats),
                  ],
                )
              : Column(
                  children: [
                    ring,
                    const SizedBox(height: 16),
                    Align(alignment: Alignment.centerLeft, child: stats),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        ranges,
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.bodySmall?.copyWith(color: context.palette.muted)),
        Text(value, style: t.headlineSmall),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.color,
    required this.track,
  });
  final double value;
  final Color color, track;

  static const _width = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}
