import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/data/core_providers.dart';
import '../core/l10n/l10n.dart';
import '../core/presentation/routes.dart';
import '../core/theme/plate_theme.dart';
import '../core/widgets/widgets.dart';
import '../features/auth/data/account_providers.dart';
import '../features/auth/presentation/account_section.dart';

/// The four main screens. They are tabs, and the phone's bottom bar shows
/// these same four.
const mainDestinations = [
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

/// Everything the wide layout lists in its sidebar, top to bottom. [branch] is
/// the page's place in the app shell. On a phone the same pages sit behind the
/// four tabs, mostly under You.
const sidebarItems = [
  (
    branch: 0,
    label: 'Today',
    icon: Icons.today_outlined,
    selected: Icons.today_rounded,
  ),
  (
    branch: 1,
    label: 'Decide',
    icon: Icons.compare_arrows_rounded,
    selected: Icons.compare_arrows_rounded,
  ),
  (
    branch: 2,
    label: 'Nearby',
    icon: Icons.place_outlined,
    selected: Icons.place_rounded,
  ),
  (
    branch: 4,
    label: 'Progress',
    icon: Icons.insights_outlined,
    selected: Icons.insights_rounded,
  ),
  (
    branch: 5,
    label: 'Text messages',
    icon: Icons.sms_outlined,
    selected: Icons.sms_rounded,
  ),
  (
    branch: 7,
    label: 'Profile and goals',
    icon: Icons.person_outline_rounded,
    selected: Icons.person_rounded,
  ),
  (
    branch: 8,
    label: 'Find a nutritionist',
    icon: Icons.medical_services_outlined,
    selected: Icons.medical_services_rounded,
  ),
  (
    branch: 9,
    label: 'Export stats',
    icon: Icons.file_download_outlined,
    selected: Icons.file_download_rounded,
  ),
  (
    branch: 6,
    label: 'Settings',
    icon: Icons.settings_outlined,
    selected: Icons.settings_rounded,
  ),
];

/// Whether the sidebar is folded down to icons. Kept here so it stays folded
/// while moving between pages.
class SidebarFolded extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

final sidebarFoldedProvider = NotifierProvider<SidebarFolded, bool>(
  SidebarFolded.new,
);

/// The wide layout's side rail: logo, Log meal, then every page in [sidebarItems].
/// [selected] and what [onSelect] receives are places in the app shell.
class AppSidebar extends ConsumerWidget {
  const AppSidebar({super.key, required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final collapsed = ref.watch(sidebarFoldedProvider);
    final place = sidebarItems.indexWhere((item) => item.branch == selected);
    final account = demo ? null : ref.watch(accountProvider).value;
    final toggle = IconButton(
      onPressed: ref.read(sidebarFoldedProvider.notifier).toggle,
      tooltip: context.tr(collapsed ? 'Expand sidebar' : 'Collapse sidebar'),
      icon: Icon(
        collapsed
            ? Icons.keyboard_double_arrow_right_rounded
            : Icons.keyboard_double_arrow_left_rounded,
      ),
    );
    return SafeArea(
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
          child: !collapsed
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
                ),
        ),
        trailingAtBottom: true,
        trailing: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
          child: Column(
            children: [
              if (demo && !collapsed) const DemoModeTag(),
              if (account != null)
                collapsed
                    ? IconButton(
                        onPressed: () =>
                            signOutWithConfirmation(context, ref, account),
                        tooltip: context.tr('Sign out'),
                        icon: const Icon(Icons.logout_rounded),
                      )
                    : TextButton.icon(
                        onPressed: () =>
                            signOutWithConfirmation(context, ref, account),
                        icon: const Icon(Icons.logout_rounded),
                        label: Text(context.tr('Sign out')),
                      ),
              const LanguageSwitchButton(),
              const ThemeSwitchButton(),
            ],
          ),
        ),
        selectedIndex: place < 0 ? null : place,
        onDestinationSelected: (i) => onSelect(sidebarItems[i].branch),
        destinations: [
          for (final item in sidebarItems)
            NavigationRailDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.selected),
              label: Text(context.tr(item.label)),
            ),
        ],
      ),
    );
  }
}
