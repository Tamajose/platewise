import 'package:material_ui/material_ui.dart';

import '../theme/plate_theme.dart';
import '../../core/l10n/l10n.dart';

/// The PlateWise mark: a green plate seen from above with a white circular
/// progress ring inside it, part filled, as the day's calories are against the
/// target. The same drawing is used for the app icons.
class PlateMark extends StatelessWidget {
  const PlateMark({super.key, this.size = 34, this.onDark = false});

  /// Width and height of the square the mark is drawn in.
  final double size;

  /// Set when the mark sits on a dark or green background, where the plate gets
  /// a lighter rim so its edge still shows.
  final bool onDark;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: PlateMarkPainter(
        onDark: onDark,
        lightPlate: Theme.brightnessOf(context) == Brightness.dark && !onDark,
      ),
    ),
  );
}

/// Paints the mark. The numbers are fractions of the mark's width.
class PlateMarkPainter extends CustomPainter {
  const PlateMarkPainter({this.onDark = false, this.lightPlate = false});

  final bool onDark;

  /// Draws a white plate with a green ring, for dark mode.
  final bool lightPlate;

  static const rimThickness = .045;
  static const wellRadius = .405;
  static const ringRadius = .265;
  static const ringThickness = .1;
  static const dotRadius = .06;
  static const startDegrees = -90.0;
  static const sweepDegrees = 250.0;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.shortestSide;
    final center = size.center(Offset.zero);
    const white = Color(0xFFFFFFFF);
    final plate = lightPlate ? white : PlateColors.forest;
    final ink = lightPlate ? PlateColors.forest : white;

    // The plate: a green disc with a fine rim and a shallow well in the middle.
    canvas.drawCircle(center, width / 2, Paint()..color = plate);
    canvas.drawCircle(
      center,
      width / 2 - width * rimThickness / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * rimThickness
        ..color = ink.withValues(
          alpha: lightPlate ? .25 : (onDark ? .45 : .22),
        ),
    );
    canvas.drawCircle(
      center,
      width * wellRadius,
      Paint()..color = ink.withValues(alpha: .07),
    );

    // The progress ring inside it: a faint track and a white filled part.
    final radius = width * ringRadius;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * ringThickness
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(
      center,
      radius,
      stroke..color = ink.withValues(alpha: .25),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startDegrees * 3.141592653589793 / 180,
      sweepDegrees * 3.141592653589793 / 180,
      false,
      stroke..color = ink,
    );
    canvas.drawCircle(center, width * dotRadius, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(PlateMarkPainter old) =>
      old.onDark != onDark || old.lightPlate != lightPlate;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final textScale = MediaQuery.textScalerOf(context).scale(20) / 20;
      if (constraints.maxWidth < 140 * textScale.clamp(1.0, double.infinity)) {
        final size = constraints.maxWidth.clamp(0.0, 34.0);
        return Semantics(
          label: context.tr('PlateWise'),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PlateMark(size: size),
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PlateMark(size: 30),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              context.tr('PlateWise'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 22,
                letterSpacing: -.4,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    },
  );
}
