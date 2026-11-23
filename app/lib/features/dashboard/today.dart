import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import '../meal_logging/review.dart';
import '../hydration/water.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(overviewProvider);
    return state.when(
      loading: () =>
          const PageScroll(children: [LoadingState('Opening your log…')]),
      error: (e, _) => PageScroll(
        children: [
          ErrorState(
            visibleError(e),
            retry: () => ref.invalidate(overviewProvider),
          ),
        ],
      ),
      data: (data) {
        final today = data.today;
        return PageScroll(
          maxWidth: 1080,
          onRefresh: () async {
            ref.invalidate(overviewProvider);
            await ref.read(overviewProvider.future);
          },
          children: [
            PageHeading(
              'Today',
              eyebrow: DateFormat('EEEE, MMMM d').format(today.day),
            ),
            const SizedBox(height: 20),
            AdaptiveColumns(
              primary: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CalorieSummary(today),
                  const SizedBox(height: 12),
                  AdaptiveColumns(
                    breakpoint: 335,
                    primaryFlex: 1,
                    secondaryFlex: 1,
                    primary: PrimaryButton(
                      'Compare meals',
                      icon: Icons.compare_arrows_rounded,
                      onPressed: () => context.go('/decide'),
                    ),
                    secondary: SecondaryButton(
                      'Log meal',
                      icon: Icons.add_rounded,
                      onPressed: () => context.push('/log'),
                    ),
                  ),
                ],
              ),
              secondary: WaterQuickAdd(
                today,
                data.profile?.waterGoal ?? 2000,
                compact: true,
              ),
            ),
            const SizedBox(height: 24),
            const SectionTitle('Meals today'),
            const SizedBox(height: 9),
            if (today.meals.isEmpty)
              const EmptyState(
                'No meals logged yet',
                'Add a meal to see your estimated intake here.',
              )
            else
              Surface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                child: Column(
                  children: [
                    for (
                      var index = 0;
                      index < today.meals.length;
                      index++
                    ) ...[
                      if (index != 0) const Divider(indent: 50),
                      MealListItem(today.meals[index], data.zone),
                    ],
                  ],
                ),
              ),
            if (data.pendingAssets > 0) ...[
              const SizedBox(height: 11),
              ErrorState(
                'A removed photo is still pending cleanup.',
                retry: () async {
                  try {
                    await ref.read(repositoryProvider).retryMediaCleanup();
                  } on Object catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(visibleError(e))));
                    }
                  } finally {
                    ref.invalidate(overviewProvider);
                  }
                },
              ),
            ],
            const SizedBox(height: 14),
            const DisclaimerNotice(),
          ],
        );
      },
    );
  }
}

class CalorieSummary extends StatelessWidget {
  const CalorieSummary(this.log, {super.key});
  final DayLog log;
  @override
  Widget build(BuildContext context) {
    final target = log.target, consumed = log.representative;
    final remaining = target == null ? null : target - consumed;
    final aboveTarget = remaining != null && remaining < 0;
    final progress = target != null && target > 0 ? consumed / target : null;
    final accent = aboveTarget ? const Color(0xFFFFCF94) : PlateColors.lime;
    final style = Theme.of(context).textTheme;
    final detail = target == null
        ? 'Set a target in Settings'
        : '${number(consumed)} logged · ${number(target)} target';
    return Container(
      decoration: const BoxDecoration(
        color: PlateColors.deep,
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, size) {
              final showRim =
                  progress != null &&
                  size.maxWidth >= 238 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 20;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Daily calorie estimate',
                              style: style.labelLarge?.copyWith(
                                color: const Color(0xFFE0E9DA),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              number(remaining?.abs() ?? consumed),
                              style: style.displaySmall?.copyWith(
                                color: accent,
                              ),
                            ),
                            Text(
                              target == null
                                  ? 'kcal logged'
                                  : aboveTarget
                                  ? 'kcal above target'
                                  : 'kcal remaining',
                              style: style.bodyMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (showRim) ...[
                        const SizedBox(width: 12),
                        _PlateGauge(
                          progress,
                          accent,
                          size.maxWidth >= 400 ? 120 : 84,
                        ),
                      ],
                    ],
                  ),
                  if (progress != null && !showRim) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: progress.clamp(0, 1).toDouble(),
                      color: accent,
                      backgroundColor: const Color(0xFF527060),
                      semanticsLabel: 'Daily calorie target logged',
                    ),
                  ],
                ],
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 11),
            child: Divider(color: Color(0xFF567D68)),
          ),
          Text(detail, style: style.labelLarge?.copyWith(color: Colors.white)),
          const SizedBox(height: 3),
          Text(
            log.logged
                ? 'Intake range · ${log.intake.label} kcal'
                : 'Estimates appear after your first confirmed meal.',
            style: style.bodySmall?.copyWith(color: const Color(0xFFDEF0E0)),
          ),
          if (target != null && log.logged)
            Text(
              'Remaining range · ${log.intake.remaining(target).label} kcal',
              style: style.bodySmall?.copyWith(color: const Color(0xFFDEF0E0)),
            ),
        ],
      ),
    );
  }
}

class _PlateGauge extends StatelessWidget {
  const _PlateGauge(this.progress, this.color, this.size);
  final double progress, size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final percentage = (progress * 100).round();
    return Semantics(
      label: '$percentage percent of target logged',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: progress.clamp(0, 1).toDouble(),
              strokeWidth: 5,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: const Color(0xFF527060),
            ),
            Padding(
              padding: const EdgeInsets.all(11),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF6B8675)),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$percentage%',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: color),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MealListItem extends ConsumerWidget {
  const MealListItem(this.meal, this.zone, {super.key});
  final SavedMeal meal;
  final String zone;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    contentPadding: const EdgeInsets.only(left: 3),
    onTap: () => context.push('/review', extra: ReviewArgs(meal.editable)),
    leading: IconTile(
      meal.draft.source == MealSource.photo
          ? Icons.photo_camera_outlined
          : Icons.restaurant_outlined,
    ),
    title: Text(
      meal.draft.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium,
    ),
    subtitle: Text(
      '${DateFormat.jm().format(localTime(meal.at, zone))} · ${meal.range.label} kcal',
    ),
    trailing: PopupMenuButton<String>(
      tooltip: 'Actions for ${meal.draft.title}',
      onSelected: (value) async {
        if (value == 'edit') {
          await context.push('/review', extra: ReviewArgs(meal.editable));
          return;
        }
        final yes = await ConfirmationSheet.ask(
          context,
          title: 'Delete this meal?',
          message: 'This removes the meal and any photo saved with it.',
          action: 'Delete meal',
          danger: true,
        );
        if (!yes || !context.mounted) return;
        try {
          await ref.read(repositoryProvider).deleteMeal(meal.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Meal deleted')));
          }
        } on Object catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(visibleError(e))));
          }
        } finally {
          ref.invalidate(overviewProvider);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Edit meal')),
        PopupMenuItem(value: 'delete', child: Text('Delete meal')),
      ],
    ),
  );
}
