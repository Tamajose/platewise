import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/data/core_providers.dart';
import '../core/presentation/routes.dart';
import '../core/theme/plate_theme.dart';
import '../core/widgets/widgets.dart';
import '../core/l10n/l10n.dart';

const _destinations = [
  (
    path: Routes.today,
    label: 'Today',
    icon: Icons.today_outlined,
    selected: Icons.today_rounded,
  ),
  (
    path: Routes.decide,
    label: 'Decide',
    icon: Icons.compare_arrows_rounded,
    selected: Icons.compare_arrows_rounded,
  ),
  (
    path: Routes.nearby,
    label: 'Nearby',
    icon: Icons.place_outlined,
    selected: Icons.place_rounded,
  ),
  (
    path: Routes.me,
    label: 'You',
    icon: Icons.person_outline_rounded,
    selected: Icons.person_rounded,
  ),
];

/// The frame around the four main screens: a bottom bar on narrow screens and
/// a side rail on wide ones. The rail folds down to icons.
class AppShell extends ConsumerStatefulWidget {
  const AppShell(this.navigationShell, {super.key});

  /// Holds the four screens, keeps each one alive, and knows which is showing.
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool collapsed = false;

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final wide =
        MediaQuery.sizeOf(context).width >= 1000 &&
        MediaQuery.textScalerOf(context).scale(14) <= 20;
    final selected = widget.navigationShell.currentIndex;
    // Choosing the tab already showing returns it to its first screen.
    void go(int index) => widget.navigationShell.goBranch(
      index,
      initialLocation: index == selected,
    );

    return Scaffold(
      appBar: wide
          ? null
          : PlateAppBar(
              title: const Wordmark(),
              // Language and appearance stay one tap away.
              actions: [
                const LanguageSwitchButton(),
                const ThemeSwitchButton(),
                if (demo)
                  const Padding(
                    padding: EdgeInsets.only(right: 16),
                    child: Center(child: DemoModeTag()),
                  ),
              ],
            ),
      body: Row(
        children: [
          if (wide) ...[
            SafeArea(
              right: false,
              child: NavigationRail(
                extended: !collapsed,
                minExtendedWidth: 224,
                minWidth: 76,
                scrollable: true,
                backgroundColor: context.palette.surface,
                indicatorColor: context.palette.sage,
                indicatorShape: const StadiumBorder(),
                leading: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 18),
                  child: Builder(
                    builder: (context) {
                      final toggle = IconButton(
                        onPressed: () => setState(() => collapsed = !collapsed),
                        tooltip: context.tr(
                          collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                        ),
                        icon: Icon(
                          collapsed
                              ? Icons.keyboard_double_arrow_right_rounded
                              : Icons.keyboard_double_arrow_left_rounded,
                        ),
                      );
                      return !collapsed
                          ? SizedBox(
                              width: 200,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(child: Wordmark()),
                                      toggle,
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed: () => context.push(Routes.log),
                                    icon: const Icon(Icons.add_rounded),
                                    label: Text(context.tr('Log meal')),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: [
                                // Folded away, the sidebar keeps only the mark.
                                Semantics(
                                  label: context.tr('PlateWise'),
                                  child: const PlateMark(size: 36),
                                ),
                                const SizedBox(height: 10),
                                toggle,
                                const SizedBox(height: 8),
                                IconButton.filled(
                                  onPressed: () => context.push(Routes.log),
                                  tooltip: context.tr('Log meal'),
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            );
                    },
                  ),
                ),
                trailingAtBottom: true,
                trailing: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                  child: Column(
                    children: [
                      if (demo && !collapsed) const DemoModeTag(),
                      const LanguageSwitchButton(),
                      const ThemeSwitchButton(),
                    ],
                  ),
                ),
                selectedIndex: selected,
                onDestinationSelected: go,
                destinations: [
                  for (final item in _destinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selected),
                      label: Text(context.tr(item.label)),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
          ],
          Expanded(
            key: const ValueKey('active-screen'),
            child: widget.navigationShell,
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              // The round Log button sits in the middle, between two tabs on
              // each side. It opens a screen and is never the selected tab.
              selectedIndex: selected < 2 ? selected : selected + 1,
              onDestinationSelected: (index) {
                if (index == 2) {
                  context.push(Routes.log);
                } else {
                  go(index > 2 ? index - 1 : index);
                }
              },
              destinations: [
                for (var i = 0; i < _destinations.length + 1; i++)
                  if (i == 2)
                    NavigationDestination(
                      icon: const _LogButton(),
                      label: context.tr('Log'),
                      tooltip: context.tr('Log meal'),
                    )
                  else
                    NavigationDestination(
                      icon: Icon(_destinations[i > 2 ? i - 1 : i].icon),
                      selectedIcon: Icon(
                        _destinations[i > 2 ? i - 1 : i].selected,
                      ),
                      label: context.tr(_destinations[i > 2 ? i - 1 : i].label),
                    ),
              ],
            ),
    );
  }
}

/// The round button in the middle of the bottom bar that starts logging a meal.
class _LogButton extends StatelessWidget {
  const _LogButton();

  @override
  Widget build(BuildContext context) => SizedBox(
    // The slot is as tall as an ordinary icon, so the label under it lines
    // up with the other tabs. The button is drawn larger than the slot.
    width: 24,
    height: 24,
    child: OverflowBox(
      maxWidth: 44,
      maxHeight: 44,
      child: Transform.translate(
        offset: const Offset(0, -4),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: context.palette.forest,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: context.palette.forest.withValues(alpha: .25),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            Icons.restaurant_rounded,
            color: context.palette.onForest,
            size: 22,
          ),
        ),
      ),
    ),
  );
}
