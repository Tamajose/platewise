import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/plate_theme.dart';

class IndicatorTag extends StatelessWidget {
  const IndicatorTag(
    this.label, {
    super.key,
    this.icon,
    this.foreground,
    this.background,
  });
  final String label;
  final IconData? icon;

  /// Colours for the tag. They default to the accent green on a pale tint.
  final Color? foreground, background;
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fore = foreground ?? palette.forest;
    final back = background ?? palette.sage;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fore),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: fore, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Identifies sample data when the toolbar has room for only a short label.
class DemoModeTag extends StatelessWidget {
  const DemoModeTag({super.key});

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    return IndicatorTag(context.tr(compact ? 'Demo' : 'Demo mode'));
  }
}

class DisclaimerNotice extends StatelessWidget {
  const DisclaimerNotice({
    super.key,
    this.text = 'PlateWise provides general nutrition estimates and is not medical advice.',
  });
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.info_outline_rounded, size: 17, color: context.palette.muted),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          context.tr(text),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.palette.muted),
        ),
      ),
    ],
  );
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color, this.ink});
  final IconData icon;
  final Color? color, ink;
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: color ?? context.palette.sage,
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: 20, color: ink ?? context.palette.forest),
  );
}
