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
          onRefresh: () async {
            ref.invalidate(overviewProvider);
            await ref.read(overviewProvider.future);
          },
          children: [
            PageHeading(
              'Today',
              eyebrow: DateFormat('EEEE, MMMM d').format(today.day),
              detail: 'Here’s what you’ve logged so far.',
            ),
            const SizedBox(height: 17),
            CalorieSummary(today),
            const SizedBox(height: 13),
            LayoutBuilder(
              builder: (context, constraints) {
                final log = PrimaryButton(
                  'Log meal',
                  icon: Icons.add_rounded,
                  onPressed: () => context.push('/log'),
                );
                final compare = SecondaryButton(
                  'Compare meals',
                  icon: Icons.compare_arrows_rounded,
                  onPressed: () => context.go('/decide'),
                );
                return constraints.maxWidth < 305 ||
                        MediaQuery.textScalerOf(context).scale(14) > 20
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [log, const SizedBox(height: 8), compare],
                      )
                    : Row(
                        children: [
                          Expanded(child: log),
                          const SizedBox(width: 10),
                          Expanded(child: compare),
                        ],
                      );
              },
            ),
            const SizedBox(height: 19),
            WaterQuickAdd(
              today,
              data.profile?.waterGoal ?? 2000,
              compact: true,
            ),
            const SizedBox(height: 19),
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
    final int over = remaining != null && remaining < 0 ? remaining.abs() : 0;
    final style = Theme.of(context).textTheme;
    final detail = target == null
        ? 'Set a target in Settings'
        : '${number(consumed)} logged  /  ${number(target)} target';
    return Container(
      decoration: BoxDecoration(
        color: PlateColors.deep,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF215640), PlateColors.deep],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily calorie estimate',
                      style: style.labelLarge?.copyWith(
                        color: const Color(0xFFDEF0E0),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      number(over > 0 ? over : remaining ?? consumed),
                      style: style.displaySmall?.copyWith(
                        color: PlateColors.lime,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      target == null
                          ? 'kcal logged'
                          : over > 0
                          ? 'kcal above target'
                          : 'kcal remaining',
                      style: style.bodyMedium?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
              if (target != null &&
                  MediaQuery.textScalerOf(context).scale(14) < 21) ...[
                const SizedBox(width: 10),
                Semantics(
                  label:
                      '${(consumed / target * 100).round()} percent of target logged',
                  child: SizedBox.square(
                    dimension: 75,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: (consumed / target).clamp(0, 1).toDouble(),
                          strokeWidth: 6,
                          strokeCap: StrokeCap.round,
                          color: PlateColors.lime,
                          backgroundColor: const Color(0xFF517361),
                        ),
                        const Icon(
                          Icons.restaurant_rounded,
                          color: PlateColors.lime,
                          size: 27,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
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
