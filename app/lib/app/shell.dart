import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/data/core_providers.dart';
import '../core/presentation/routes.dart';
import '../core/theme/plate_theme.dart';
import '../core/widgets/widgets.dart';
import 'sidebar.dart';
import '../core/l10n/l10n.dart';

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
  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final wide = useSidebar(context);
    final selected = widget.navigationShell.currentIndex;
    // Choosing the tab already showing returns it to its first screen.
    void go(int index) => widget.navigationShell.goBranch(
      index,
      initialLocation: index == selected,
    );

    return Scaffold(
      // The pages after the four tabs bring their own bar on a phone.
      appBar: wide || selected >= mainDestinations.length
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
            AppSidebar(selected: selected, onSelect: go),
            const VerticalDivider(width: 1),
          ],
          Expanded(
            key: const ValueKey('active-screen'),
            // Beside the sidebar a page needs no bar of its own.
            child: wide
                ? FramedBySidebar(child: widget.navigationShell)
                : widget.navigationShell,
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              // The round Log button sits in the middle, between two tabs on
              // each side. It opens a screen and is never the selected tab.
              // The pages after the four tabs belong to You on a phone.
              selectedIndex: selected < 2
                  ? selected
                  : (selected < mainDestinations.length ? selected : 3) + 1,
              onDestinationSelected: (index) {
                if (index == 2) {
                  context.push(Routes.log);
                } else {
                  go(index > 2 ? index - 1 : index);
                }
              },
              destinations: [
                for (var i = 0; i < mainDestinations.length + 1; i++)
                  if (i == 2)
                    NavigationDestination(
                      icon: const _LogButton(),
                      label: context.tr('Log'),
                      tooltip: context.tr('Log meal'),
                    )
                  else
                    NavigationDestination(
                      icon: Icon(mainDestinations[i > 2 ? i - 1 : i].icon),
                      selectedIcon: Icon(
                        mainDestinations[i > 2 ? i - 1 : i].selected,
                      ),
                      label: context.tr(
                        mainDestinations[i > 2 ? i - 1 : i].label,
                      ),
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
