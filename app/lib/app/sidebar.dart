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

typedef SidebarItem = ({
  int branch,
  String label,
  IconData icon,
  IconData selected,
});

/// Everything the wide layout lists in its sidebar, in groups, top to bottom.
/// [SidebarItem.branch] is the page's place in the app shell. On a phone the
/// same pages sit behind the four tabs, mostly under You.
const sidebarGroups = <({String heading, List<SidebarItem> items})>[
  (
    heading: 'Track',
    items: [
      (
        branch: 0,
        label: 'Today',
        icon: Icons.today_outlined,
        selected: Icons.today_rounded,
      ),
      (
        branch: 4,
        label: 'Progress',
        icon: Icons.insights_outlined,
        selected: Icons.insights_rounded,
      ),
    ],
  ),
  (
    heading: 'Eat',
    items: [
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
        branch: 8,
        label: 'Find a nutritionist',
        icon: Icons.medical_services_outlined,
        selected: Icons.medical_services_rounded,
      ),
    ],
  ),
  (
    heading: 'You',
    items: [
      (
        branch: 7,
        label: 'Profile and goals',
        icon: Icons.person_outline_rounded,
        selected: Icons.person_rounded,
      ),
      (
        branch: 5,
        label: 'Text messages',
        icon: Icons.sms_outlined,
        selected: Icons.sms_rounded,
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
    ],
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

const _openWidth = 252.0;
const _foldedWidth = 76.0;

/// The wide layout's sidebar: logo, Log meal, the pages in groups, then the
/// language, appearance and sign out controls at the foot. [selected] and what
/// [onSelect] receives are places in the app shell.
class AppSidebar extends ConsumerWidget {
  const AppSidebar({super.key, required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final collapsed = ref.watch(sidebarFoldedProvider);
    final account = demo ? null : ref.watch(accountProvider).value;
    final width = collapsed ? _foldedWidth : _openWidth;
    final toggle = IconButton(
      onPressed: ref.read(sidebarFoldedProvider.notifier).toggle,
      tooltip: context.tr(collapsed ? 'Expand sidebar' : 'Collapse sidebar'),
      icon: Icon(
        collapsed
            ? Icons.keyboard_double_arrow_right_rounded
            : Icons.keyboard_double_arrow_left_rounded,
      ),
    );
    void signOut() => signOutWithConfirmation(context, ref, account!);

    final content = Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            collapsed ? 0 : 16,
            14,
            collapsed ? 0 : 8,
            0,
          ),
          child: collapsed
              ? Column(
                  children: [
                    Semantics(
                      label: context.tr('PlateWise'),
                      child: const PlateMark(size: 36),
                    ),
                    const SizedBox(height: 2),
                    toggle,
                  ],
                )
              : Row(
                  children: [
                    const Expanded(child: Wordmark()),
                    toggle,
                  ],
                ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            collapsed ? 0 : 16,
            8,
            collapsed ? 0 : 16,
            4,
          ),
          child: collapsed
              ? IconButton.filled(
                  onPressed: () => context.push(Routes.log),
                  tooltip: context.tr('Log meal'),
                  icon: const Icon(Icons.add_rounded),
                )
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => context.push(Routes.log),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(context.tr('Log meal')),
                  ),
                ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: collapsed ? 12 : 12),
            children: [
              for (var g = 0; g < sidebarGroups.length; g++) ...[
                if (collapsed)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 8,
                    ),
                    child: g == 0
                        ? const SizedBox(height: 4)
                        : Divider(height: 1, color: palette.line),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    child: Text(
                      context.tr(sidebarGroups[g].heading).toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.muted,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                for (final item in sidebarGroups[g].items)
                  SidebarRow(
                    label: context.tr(item.label),
                    icon: item.branch == selected ? item.selected : item.icon,
                    selected: item.branch == selected,
                    collapsed: collapsed,
                    onTap: () => onSelect(item.branch),
                  ),
              ],
            ],
          ),
        ),
        Divider(height: 1, color: palette.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Theme(
            data: Theme.of(context)
                .copyWith(visualDensity: VisualDensity.compact),
            child: Column(
              children: [
                if (demo && !collapsed)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: DemoModeTag(),
                  ),
                if (collapsed) ...[
                  const LanguageSwitchButton(),
                  const ThemeSwitchButton(),
                ] else
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [LanguageSwitchButton(), ThemeSwitchButton()],
                  ),
                if (account != null)
                  SidebarRow(
                    label: context.tr('Sign out'),
                    icon: Icons.logout_rounded,
                    selected: false,
                    collapsed: collapsed,
                    quiet: true,
                    onTap: signOut,
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    return SafeArea(
      right: false,
      child: AnimatedContainer(
        duration: reducedMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: width,
        color: palette.surface,
        // Laid out at its final width and clipped while the sidebar slides, so
        // nothing squeezes or overflows on the way.
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: width,
            maxWidth: width,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// One row of the sidebar: icon and name, with a soft pill behind the whole
/// row when it is the current page. Folded, it is the icon alone with a tip.
class SidebarRow extends StatelessWidget {
  const SidebarRow({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.collapsed,
    required this.onTap,
    this.quiet = false,
  });

  final String label;
  final IconData icon;
  final bool selected, collapsed;

  /// Muted, for an action that is not a place to go, such as sign out.
  final bool quiet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ink = quiet && !selected ? palette.muted : palette.ink;
    final row = AnimatedContainer(
      duration: reducedMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      height: 40,
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
      decoration: BoxDecoration(
        color: selected ? palette.sage : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: collapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: selected ? palette.forest : (quiet ? palette.muted : ink),
          ),
          if (!collapsed) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Semantics(
        button: true,
        selected: selected,
        label: collapsed ? label : null,
        excludeSemantics: collapsed,
        child: Tooltip(
          message: collapsed ? label : '',
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}
