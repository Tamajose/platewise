import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/journey_providers.dart';
import '../domain/journey.dart';
import 'journey_actions.dart';
import 'journey_charts.dart';
import 'journey_dialogs.dart';

/// Calories burned, weight check-ins and the person's own goals, all typed in
/// by hand for now. Today's calorie ring is not changed by what is burned.
/// It is the "Burned" half of Today, so it has no page or heading of its own.
class JourneyView extends ConsumerWidget {
  const JourneyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(overviewProvider).value;
    return ref
        .watch(journeyProvider)
        .whenAnimated(
          loading: () => const PageLoading(),
          error: (e, _) => ErrorState(
            failureMessage(e),
            retry: () => ref.invalidate(journeyProvider),
          ),
          data: (journey) => _Content(journey, overview),
        );
  }
}

class _Content extends ConsumerWidget {
  const _Content(this.journey, this.overview);
  final Journey journey;
  final Overview? overview;

  Future<void> remove(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required Future<String?> Function() action,
  }) async {
    final yes = await ConfirmationSheet.ask(
      context,
      title: title,
      message: context.tr('This entry will be removed from your journey.'),
      action: context.tr('Remove entry'),
      danger: true,
    );
    if (!yes || !context.mounted) return;
    final error = await action();
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = overview?.profile;
    final zone = overview?.zone ?? 'Asia/Dhaka';
    final today = overview?.todayDate ?? dayAt(DateTime.now());
    final us = profile?.units == 'us';
    final burned = journey.burnedOn(today, zone);
    final eaten = overview?.today.representative ?? 0;
    final goal = journey.goal;
    final actions = ref.read(journeyActionsProvider);
    final weightKg = journey.latestWeight?.kg ?? profile?.weight ?? 70;
    final theme = Theme.of(context).textTheme;
    final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 90));
    final recentWeights = journey.weights
        .where((w) => w.at.isAfter(cutoff))
        .toList();
    final latest = journey.latestWeight;
    final change = recentWeights.length < 2
        ? null
        : displayWeight(recentWeights.last.kg, us: us) -
              displayWeight(recentWeights.first.kg, us: us);
    final unit = us ? context.tr('lb') : context.tr('kg');
    String weightText(double kg) => context.number(
      double.parse(displayWeight(kg, us: us).toStringAsFixed(1)),
    );

    final kcal = context.tr('kcal');

    // Today's burn: the ring beside a short ledger, then the one thing to do.
    final burnCard = Surface(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.tr('Burned today'), style: theme.titleMedium),
          ),
          const SizedBox(height: 18),
          _BurnRing(
            burned: burned,
            goal: goal.dailyBurn,
            ledger: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (goal.dailyBurn != null) ...[
                  LedgerLine(
                    context.tr('Daily goal'),
                    context.number(goal.dailyBurn!),
                    unit: kcal,
                  ),
                  if (overview != null) const LedgerRule(),
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      context.tr('Set a daily burn goal to fill the ring.'),
                      style: theme.bodySmall?.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ),
                if (overview != null) ...[
                  LedgerLine(
                    context.tr('Eaten'),
                    context.number(eaten),
                    unit: kcal,
                  ),
                  const LedgerRule(),
                  LedgerLine(
                    context.tr('Eaten minus burned'),
                    context.number(eaten - burned),
                    unit: kcal,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            context.tr('Log activity'),
            color: context.palette.burn,
            icon: Icons.directions_walk_rounded,
            onPressed: () => askActivity(context, weightKg: weightKg),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: context.palette.line),
          const SizedBox(height: 14),
          CardNote(
            context.tr(
              'Log what you burn and how your weight moves. Every number here is one you enter.',
            ),
          ),
        ],
      ),
    );

    final weekCard = Surface(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.tr('Last 7 days'), style: theme.titleMedium),
          ),
          const SizedBox(height: 12),
          BurnChart(journey: journey, today: today, zone: zone),
        ],
      ),
    );

    final activity = journey.activities.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(context.tr('Recent activity')),
              const SizedBox(height: 4),
              for (final a in journey.activities.reversed.take(8))
                _Row(
                  icon: a.kind == ActivityKind.steps
                      ? Icons.directions_walk_rounded
                      : Icons.fitness_center_rounded,
                  title: a.kind == ActivityKind.steps
                      ? context.tr('{p0} steps', {
                          'p0': context.number(a.steps!),
                        })
                      : [
                          a.label ?? context.tr('Workout'),
                          context.tr('{p0} min', {
                            'p0': context.number(a.minutes!),
                          }),
                        ].join(' · '),
                  subtitle:
                      '${context.tr('{p0} kcal', {'p0': context.number(a.calories)})} · ${context.dateFormat('MMM d').format(localTime(a.at, zone))}',
                  menuLabel: context.tr('Activity entry actions'),
                  onRemove: () => remove(
                    context,
                    ref,
                    title: context.tr('Remove activity?'),
                    action: () => actions.removeActivity(a.id),
                  ),
                ),
            ],
          );

    final weightCard = Surface(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.tr('Weight'), style: theme.titleMedium),
          ),
          const SizedBox(height: 10),
          if (latest == null) ...[
            Text(context.tr('No weight logged yet'), style: theme.titleSmall),
            const SizedBox(height: 2),
            Text(
              context.tr('Add a check-in to see how it moves over time.'),
              style: theme.bodySmall?.copyWith(color: context.palette.muted),
            ),
          ] else ...[
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: weightText(latest.kg),
                    style: theme.headlineMedium,
                  ),
                  TextSpan(text: ' $unit', style: theme.titleMedium),
                ],
              ),
            ),
            if (change != null)
              Text(
                change == 0
                    ? context.tr('No change in the last 90 days')
                    : context.tr('{p0} {p1} over the last 90 days', {
                        'p0':
                            '${change > 0 ? '+' : '−'}${context.number(double.parse(change.abs().toStringAsFixed(1)))}',
                        'p1': unit,
                      }),
                style: theme.bodySmall?.copyWith(color: context.palette.muted),
              ),
            const SizedBox(height: 12),
            WeightChart(weights: recentWeights, goalKg: goal.weightKg, us: us),
          ],
          const SizedBox(height: 14),
          SecondaryButton(
            context.tr('Log weight'),
            icon: Icons.monitor_weight_outlined,
            onPressed: () => askWeight(context, us: us),
          ),
          for (final w in journey.weights.reversed.take(4))
            _Row(
              icon: Icons.monitor_weight_outlined,
              title: '${weightText(w.kg)} $unit',
              subtitle: context
                  .dateFormat('MMM d')
                  .format(localTime(w.at, zone)),
              menuLabel: context.tr('Weight entry actions'),
              onRemove: () => remove(
                context,
                ref,
                title: context.tr('Remove weight entry?'),
                action: () => actions.removeWeight(w.id),
              ),
            ),
        ],
      ),
    );

    final goalsCard = Surface(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.tr('Your goals'), style: theme.titleMedium),
          ),
          const SizedBox(height: 8),
          LedgerLine(
            context.tr('Goal weight'),
            goal.weightKg == null
                ? context.tr('Not set')
                : weightText(goal.weightKg!),
            unit: goal.weightKg == null ? null : unit,
          ),
          const LedgerRule(),
          LedgerLine(
            context.tr('Daily burn goal'),
            goal.dailyBurn == null
                ? context.tr('Not set')
                : context.number(goal.dailyBurn!),
            unit: goal.dailyBurn == null ? null : kcal,
          ),
          const SizedBox(height: 14),
          SecondaryButton(
            context.tr('Set goals'),
            icon: Icons.flag_outlined,
            onPressed: () => askGoal(context, goal: goal, us: us),
          ),
        ],
      ),
    );

    final disclaimer = const DisclaimerNotice(
      text: 'Calories burned and weight are numbers you enter, and step burn is only an estimate. PlateWise does not suggest how much to burn or lose. For weight advice, speak to a healthcare professional.',
    );

    // Two columns when there is room, as on Intake: the day's burn and its
    // history on the left, weight and goals on the right.
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= 860 &&
            MediaQuery.textScalerOf(context).scale(14) <= 20;
        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              burnCard,
              const SizedBox(height: 14),
              weekCard,
              const SizedBox(height: 14),
              weightCard,
              const SizedBox(height: 14),
              goalsCard,
              if (activity != null) ...[const SizedBox(height: 28), activity],
              const SizedBox(height: 24),
              disclaimer,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      burnCard,
                      const SizedBox(height: 14),
                      weekCard,
                      if (activity != null) ...[
                        const SizedBox(height: 28),
                        activity,
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      weightCard,
                      const SizedBox(height: 14),
                      goalsCard,
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            disclaimer,
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.menuLabel,
    required this.onRemove,
  });
  final IconData icon;
  final String title, subtitle, menuLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: IconTile(
        icon,
        color: context.palette.card,
        ink: context.palette.muted,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: PopupMenuButton<bool>(
        tooltip: menuLabel,
        onSelected: (_) => onRemove(),
        itemBuilder: (_) => [
          PopupMenuItem(value: true, child: Text(context.tr('Remove entry'))),
        ],
      ),
    ),
  );
}

/// Calories burned today as an orange ring that fills toward the daily burn
/// goal, with [ledger] beside it (under it when the card is narrow or the text
/// large). Without a goal the ring stays empty.
class _BurnRing extends StatelessWidget {
  const _BurnRing({
    required this.burned,
    required this.goal,
    required this.ledger,
  });
  final int burned;
  final int? goal;
  final Widget ledger;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    final muted = style.bodySmall?.copyWith(color: context.palette.muted);
    final color = context.palette.burn;
    final size = progressRingSize(context);
    final ring = ProgressRing(
      progress: goal == null ? 0 : burned / goal!,
      color: color,
      size: size,
      semanticLabel: goal == null
          ? context.tr('{p0} kcal burned today', {'p0': context.number(burned)})
          : context.tr('{p0} of {p1} kcal burned today', {
              'p0': context.number(burned),
              'p1': context.number(goal!),
            }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedCount(
                value: burned,
                builder: (context, shown) => Text(
                  context.number(shown),
                  style: style.displaySmall?.copyWith(color: color),
                ),
              ),
            ),
            Text(
              context.tr('kcal burned'),
              textAlign: TextAlign.center,
              style: muted,
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= size + 200
          ? Row(
              children: [
                ring,
                const SizedBox(width: 32),
                Expanded(child: ledger),
              ],
            )
          : Column(children: [ring, const SizedBox(height: 18), ledger]),
    );
  }
}
