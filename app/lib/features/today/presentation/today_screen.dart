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
      loading: () =>
          PageScroll(children: [LoadingState(context.tr('Opening your log…'))]),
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
        return PageScroll(
          maxWidth: 1080,
          onRefresh: () async {
            ref.invalidate(overviewProvider);
            await ref.read(overviewProvider.future);
          },
          children: [
            PageHeading(
              context.tr('Today'),
              eyebrow: context.dateFormat('EEEE, MMMM d').format(today.day),
            ),
            const SizedBox(height: 14),
            if (burned != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SegmentedButton<TodayView>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: TodayView.intake,
                        label: Text(context.tr('Intake')),
                      ),
                      ButtonSegment(
                        value: TodayView.burned,
                        label: Text(context.tr('Burned')),
                      ),
                    ],
                    selected: {view},
                    onSelectionChanged: (choice) => ref
                        .read(todayViewProvider.notifier)
                        .choose(choice.first),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (view == TodayView.burned)
              burned!(context)
            else ...[
              AdaptiveColumns(
                primary: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CalorieSummary(today),
                    if (burned != null && today.hasActivity) ...[
                      const SizedBox(height: 8),
                      // A plain link to the Burned half, with today's total.
                      Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.local_fire_department_outlined,
                            color: context.palette.burn,
                          ),
                          title: Text(context.tr('Burned today')),
                          subtitle: Text(
                            context.tr('{p0} kcal', {
                              'p0': context.number(today.burned),
                            }),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => ref
                              .read(todayViewProvider.notifier)
                              .choose(TodayView.burned),
                        ),
                      ),
                    ],
                  ],
                ),
                secondary: water ?? const SizedBox.shrink(),
              ),
              const SizedBox(height: 8),
              // A plain row between two rules: it is a link, so it needs no card.
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.insights_outlined,
                    color: context.palette.forest,
                  ),
                  title: Text(context.tr('This week')),
                  subtitle: Text(context.tr('See your weekly progress')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.progress),
                ),
              ),
              const Divider(),
              const SizedBox(height: 24),
              SectionTitle(context.tr('Meals today')),
              const SizedBox(height: 10),
              if (today.meals.isEmpty)
                EmptyState(
                  context.tr('No meals logged yet'),
                  context.tr('Add a meal to see your estimated intake here.'),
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
              const SizedBox(height: 18),
              const DisclaimerNotice(),
            ],
          ],
        );
      },
    );
  }
}
