import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/plate_theme.dart';
import 'motion.dart';

/// How long one round of the loader takes: the plate and fork arrive, rest and
/// leave. The ring turns twice in that time.
const _cycle = Duration(milliseconds: 2800);

/// A ring that keeps turning with a plate and a fork inside it. The fork slides
/// in from the left while the plate fades up, they rest for a moment, then both
/// fade away and it starts again. With reduced motion it shows the plate and
/// fork still, with no turning ring.
class PlateLoader extends StatefulWidget {
  const PlateLoader({super.key, this.size = 168});

  final double size;

  @override
  State<PlateLoader> createState() => _PlateLoaderState();
}

class _PlateLoaderState extends State<PlateLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: _cycle,
  );
  bool? still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = reducedMotion(context);
    if (reduce == still) return;
    still = reduce;
    if (reduce) {
      controller.stop();
    } else {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => CustomPaint(
              painter: _PlatePainter(
                t: controller.value,
                still: still ?? false,
                ring: palette.forest,
                track: palette.line,
                ink: palette.forest,
                plate: palette.card,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter({
    required this.t,
    required this.still,
    required this.ring,
    required this.track,
    required this.ink,
    required this.plate,
  });

  final double t;
  final bool still;
  final Color ring, track, ink, plate;

  /// 0 to 1 over [from, to], eased out so things settle gently.
  static double span(double t, double from, double to) =>
      Curves.easeOutCubic.transform(((t - from) / (to - from)).clamp(0, 1));

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final unit = size.width;
    final stroke = unit * 0.045;
    final radius = (unit - stroke) / 2;

    // The track, and an arc that runs round it.
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (!still) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius),
        -math.pi / 2 + t * 4 * math.pi,
        math.pi * 0.62,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = ring,
      );
    }

    // In: 0 to 0.22. Rest: to 0.68. Out: to 0.9. Empty for the last tenth.
    final enter = still ? 1.0 : span(t, 0, 0.22);
    final leave = still ? 0.0 : span(t, 0.68, 0.9);
    final shown = (enter * (1 - leave)).clamp(0.0, 1.0);
    if (shown <= 0) return;

    final r = unit * 0.205; // plate radius
    final forkWidth = r * 0.8;
    final gap = r * 0.42;
    final group = forkWidth + gap + r * 2;
    final left = c.dx - group / 2;
    final forkX = left + forkWidth / 2;
    final plateC = Offset(left + forkWidth + gap + r, c.dy);

    // The fork slides in from the left and drifts on to the right as it goes.
    final slide = (1 - enter) * -r * 1.1 + leave * r * 0.5;
    _fork(canvas, Offset(forkX + slide, c.dy), r, ink.withValues(alpha: shown));

    // The plate fades up and grows a little, then shrinks away.
    final scale = 0.82 + 0.18 * enter - 0.08 * leave;
    canvas.save();
    canvas.translate(plateC.dx, plateC.dy);
    canvas.scale(scale);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()..color = plate.withValues(alpha: shown),
    );
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.14
        ..color = ink.withValues(alpha: shown),
    );
    canvas.drawCircle(
      Offset.zero,
      r * 0.58,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.07
        ..color = ink.withValues(alpha: shown * 0.45),
    );
    canvas.restore();
  }

  /// A table fork standing upright, centred on [c], about 2 * [r] tall: four
  /// tines, a rounded shoulder that narrows into the neck, and a handle that
  /// widens a little towards a rounded end.
  void _fork(Canvas canvas, Offset c, double r, Color color) {
    final top = c.dy - r;
    final bottom = c.dy + r;
    final tineW = r * 0.1;
    final half = r * 0.34; // centre of the outer tines
    final shoulder = c.dy - r * 0.22; // where the tines end
    final waist = c.dy + r * 0.12; // where the head has narrowed to the neck

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = tineW
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (var i = 0; i < 4; i++) {
      final x = c.dx - half + i * (half * 2 / 3);
      canvas.drawLine(Offset(x, top + tineW / 2), Offset(x, shoulder), line);
    }

    // The head: the outer tines curve in and meet the neck.
    final fill = Paint()..color = color;
    final head = Path()
      ..moveTo(c.dx - half - tineW / 2, shoulder)
      ..lineTo(c.dx + half + tineW / 2, shoulder)
      ..cubicTo(
        c.dx + half + tineW / 2,
        shoulder + r * 0.36,
        c.dx + r * 0.1,
        waist - r * 0.2,
        c.dx + r * 0.07,
        waist,
      )
      ..lineTo(c.dx - r * 0.07, waist)
      ..cubicTo(
        c.dx - r * 0.1,
        waist - r * 0.2,
        c.dx - half - tineW / 2,
        shoulder + r * 0.36,
        c.dx - half - tineW / 2,
        shoulder,
      )
      ..close();
    canvas.drawPath(head, fill);

    // The handle: a slim neck that swells to a rounded end.
    final endR = r * 0.12;
    final handle = Path()
      ..moveTo(c.dx - r * 0.07, waist - 1)
      ..lineTo(c.dx - endR, bottom - endR)
      ..arcToPoint(
        Offset(c.dx + endR, bottom - endR),
        radius: Radius.circular(endR),
        clockwise: false,
      )
      ..lineTo(c.dx + r * 0.07, waist - 1)
      ..close();
    canvas.drawPath(handle, fill);
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.t != t ||
      old.still != still ||
      old.ring != ring ||
      old.track != track ||
      old.plate != plate;
}

/// A whole-page wait: the [PlateLoader] in the middle with a short line below.
/// Use it where the page has nothing else to show yet. Small waits inside a
/// page keep the compact `LoadingState`.
class PageLoading extends StatelessWidget {
  const PageLoading({super.key, this.message = 'Loading your plate…'});

  final String message;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    final content = Semantics(
      liveRegion: true,
      label: context.tr(message),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PlateLoader(),
          const SizedBox(height: 22),
          ExcludeSemantics(
            child: Text(
              context.tr(message),
              textAlign: TextAlign.center,
              style: style.titleMedium?.copyWith(color: context.palette.muted),
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          ? Center(child: SingleChildScrollView(child: content))
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 56),
              child: Center(child: content),
            ),
    );
  }
}
