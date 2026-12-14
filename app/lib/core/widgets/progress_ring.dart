import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/plate_theme.dart';
import 'motion.dart';

/// The ring's width, which grows with the text size so the number and label
/// inside it always fit.
double progressRingSize(BuildContext context) =>
    176 * MediaQuery.textScalerOf(context).scale(14).clamp(14, 24) / 14;

/// A ring that fills clockwise to [progress] (0 to 1) with [child] in the
/// middle. It animates when the value changes, unless motion is reduced.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.progress,
    required this.color,
    required this.size,
    required this.child,
    this.semanticLabel,
  });

  final double progress;
  final Color color;
  final double size;
  final Widget child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.clamp(0, 1).toDouble()),
        duration: reducedMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 700),
        curve: const Cubic(0.23, 1, 0.32, 1),
        builder: (context, value, child) => CustomPaint(
          painter: _RingPainter(
            value: value,
            color: color,
            track: context.palette.line,
          ),
          child: child,
        ),
        child: Center(child: child),
      ),
    ),
  );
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
