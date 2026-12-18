import 'package:material_ui/material_ui.dart';

import '../theme/plate_theme.dart';

/// One row of a ledger: the label on the left, the figure on the right. A wrap,
/// not a row: at large text the figure drops under its label instead of
/// running out of the card.
class LedgerLine extends StatelessWidget {
  const LedgerLine(this.label, this.value, {super.key, this.unit});
  final String label, value;

  /// Shown small after the figure, such as "kcal".
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 2,
        children: [
          Text(
            label,
            style: t.bodyMedium?.copyWith(color: context.palette.muted),
          ),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(value, style: t.headlineSmall),
              if (unit != null)
                Text(
                  unit!,
                  style: t.bodySmall?.copyWith(color: context.palette.muted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The hairline between ledger rows.
class LedgerRule extends StatelessWidget {
  const LedgerRule({super.key});
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, color: context.palette.line);
}

/// A quiet line with an info icon, for the note at the foot of a card.
class CardNote extends StatelessWidget {
  const CardNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.info_outline_rounded, size: 16, color: context.palette.muted),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.palette.muted),
        ),
      ),
    ],
  );
}
