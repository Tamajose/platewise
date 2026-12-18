import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/domain.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import 'calorie_summary.dart';
import 'meal_list_item.dart';
import 'today_controller.dart';
import '../../../core/l10n/l10n.dart';

/// Builds the water quick-add for [log]. The app supplies it, because water
/// belongs to another feature and features cannot import each other.
typedef WaterQuickAddBuilder = Widget Function(DayLog log, int goal);

/// Which half of Today is showing.
enum TodayView { intake, burned }

/// Remembered while the app is open, so coming back to Today shows the half
/// the person was last looking at.
class TodayViewChoice extends Notifier<TodayView> {
  @override
  TodayView build() => TodayView.intake;

  void choose(TodayView view) => state = view;
}

final todayViewProvider = NotifierProvider<TodayViewChoice, TodayView>(
  TodayViewChoice.new,
);

/// The daily log: calories against the target, today's meals, and shortcuts to
/// log a meal or compare options.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key, this.waterQuickAdd, this.burned});

  final WaterQuickAddBuilder? waterQuickAdd;

  /// The calories-burned half, supplied by the app for the same reason.
  final WidgetBuilder? burned;

  Future<void> retryCleanup(BuildContext context, WidgetRef ref) async {
    final error = await ref.read(todayActionsProvider).retryPhotoCleanup();
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(overviewProvider);
    final view = burned == null
        ? TodayView.intake
        : ref.watch(todayViewProvider);
    return state.whenAnimated(
      loading: () => const PageLoading(),
      error: (e, _) => PageScroll(
        children: [
          ErrorState(
            failureMessage(e),
            retry: () => ref.invalidate(overviewProvider),
          ),
        ],
      ),
      data: (data) {
        final today = data.today;
        final water = waterQuickAdd?.call(
          today,
          data.profile?.waterGoal ?? 2000,
        );
        final wideText = MediaQuery.textScalerOf(context).scale(14) <= 20;
        final toggle = burned == null
            ? null
            : _ViewToggle(
                view: view,
                onChanged: ref.read(todayViewProvider.notifier).choose,
              );
        final heading = PageHeading(
          context.tr('Today'),
          eyebrow: context.dateFormat('EEEE, MMMM d').format(today.day),
        );
        final meals = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(context.tr('Meals today')),
            const SizedBox(height: 10),
            if (today.meals.isEmpty)
              EmptyState(
                context.tr('No meals logged yet'),
                context.tr('Add a meal to see your estimated intake here.'),
                action: Align(
                  alignment: Alignment.centerLeft,
                  child: SecondaryButton(
                    context.tr('Log your first meal'),
                    icon: Icons.add_rounded,
                    onPressed: () => context.push(Routes.log),
                  ),
                ),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < today.meals.length; i++) ...[
                    if (i != 0) const Divider(indent: 56),
                    FadeSlideIn(
                      index: i,
                      child: MealListItem(today.meals[i], data.zone),
                    ),
                  ],
                ],
              ),
            if (data.pendingAssets > 0) ...[
              const SizedBox(height: 11),
              ErrorState(
                context.tr('A removed photo is still pending cleanup.'),
                retry: () => retryCleanup(context, ref),
              ),
            ],
          ],
        );
        final side = <Widget>[
          ?water,
          if (burned != null && today.hasActivity)
            _LinkCard(
              icon: Icons.local_fire_department_outlined,
              color: context.palette.burn,
              title: context.tr('Burned today'),
              subtitle: context.tr('{p0} kcal', {
                'p0': context.number(today.burned),
              }),
              onTap: () =>
                  ref.read(todayViewProvider.notifier).choose(TodayView.burned),
            ),
          _LinkCard(
            icon: Icons.insights_outlined,
            color: context.palette.forest,
            title: context.tr('This week'),
            subtitle: context.tr('See your weekly progress'),
            onTap: () => context.push(Routes.progress),
          ),
        ];
        return PageScroll(
          maxWidth: 1120,
          onRefresh: () async {
            ref.invalidate(overviewProvider);
            await ref.read(overviewProvider.future);
          },
          children: [
            LayoutBuilder(
              builder: (context, box) => box.maxWidth >= 640 && toggle != null
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: heading),
                        SizedBox(width: 260, child: toggle),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        if (toggle != null) ...[
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: toggle,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 22),
            if (view == TodayView.burned)
              burned!(context)
            else ...[
              LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= 860 && wideText;
                  if (!wide) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CalorieSummary(today),
                        for (final card in side) ...[
                          const SizedBox(height: 14),
                          card,
                        ],
                        const SizedBox(height: 28),
                        meals,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CalorieSummary(today),
                            const SizedBox(height: 28),
                            meals,
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < side.length; i++) ...[
                              if (i != 0) const SizedBox(height: 14),
                              side[i],
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              const DisclaimerNotice(),
            ],
          ],
        );
      },
    );
  }
}

/// A card that opens another screen: an icon, a title and one line under it.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: context.palette.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              IconTile(icon, ink: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: t.bodySmall?.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Intake / Burned switch. A coloured outline marks the half on show and
/// slides across when the choice changes: green for Intake, orange for Burned.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.view, required this.onChanged});
  final TodayView view;
  final ValueChanged<TodayView> onChanged;

  @override
  Widget build(BuildContext context) {
    final burned = view == TodayView.burned;
    final color = burned ? context.palette.burn : context.palette.forest;
    final duration = reducedMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.palette.line),
      ),
      child: Stack(
        children: [
          // The marker sits behind the labels and glides to the chosen half.
          Positioned.fill(
            child: AnimatedAlign(
              duration: duration,
              curve: Curves.easeOutCubic,
              alignment: burned ? Alignment.centerRight : Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: .5,
                heightFactor: 1,
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: color.withValues(alpha: .12),
                    border: Border.all(color: color, width: 2),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final option in TodayView.values)
                Expanded(child: _option(context, option, duration)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, TodayView option, Duration duration) {
    final on = option == view;
    final color = option == TodayView.burned
        ? context.palette.burn
        : context.palette.forest;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: on ? null : () => onChanged(option),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: AnimatedDefaultTextStyle(
            duration: duration,
            style: Theme.of(context).textTheme.labelLarge!.copyWith(
              color: on ? color : context.palette.muted,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            ),
            child: Text(
              context.tr(option == TodayView.burned ? 'Burned' : 'Intake'),
            ),
          ),
        ),
      ),
    );
  }
}
