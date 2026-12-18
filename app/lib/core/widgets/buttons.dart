import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Near-black or white, whichever reads better on [fill].
Color _readableOn(Color fill) => fill.computeLuminance() > .18
    ? const Color(0xFF14110D)
    : const Color(0xFFFFFFFF);

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.busy = false,
    this.color,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  /// Fill colour for a button tied to one theme, such as blue for water. The
  /// label switches between light and dark to stay readable on it.
  final Color? color;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    style: color == null
        ? null
        : FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: _readableOn(color!),
          ),
    child: _ButtonContent(label, icon: icon, busy: busy),
  );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.color,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Colour for the text, icon and outline of a button tied to one theme.
  final Color? color;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: color == null
        ? null
        : OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color!.withValues(alpha: .6)),
          ),
    child: _ButtonContent(label, icon: icon),
  );
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent(this.label, {this.icon, this.busy = false});
  final String label;
  final IconData? icon;
  final bool busy;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      AnimatedSize(
        duration: reducedMotion(context) ? Duration.zero : motionFast,
        curve: motionCurve,
        child: busy
            ? const Padding(
                padding: EdgeInsets.only(right: 8),
                child: SizedBox.square(
                  dimension: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : icon != null
            ? Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(icon, size: 19),
              )
            : const SizedBox.shrink(),
      ),
      Flexible(child: Text(label, textAlign: TextAlign.center)),
    ],
  );
}
