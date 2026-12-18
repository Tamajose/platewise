import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/account_providers.dart';
import 'account_section.dart';

/// The You tab: a short list of the places that belong to the person, and
/// sign out. Details live on the pages it opens.
class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    // The list never waits on the account; only sign out needs it.
    final account = demo ? null : ref.watch(accountProvider).value;
    // The wide layout lists every page in its sidebar, so there the page has
    // only sign out.
    final inSidebar = useSidebar(context);
    return PageScroll(
      children: [
        PageHeading(context.tr('You')),
        const SizedBox(height: 14),
        if (!inSidebar)
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                _Link(
                  icon: Icons.person_outline_rounded,
                  title: context.tr('Profile and goals'),
                  detail: context.tr(
                    'Account, body measures and daily targets',
                  ),
                  onTap: () => context.push(Routes.profile),
                ),
                _Link(
                  icon: Icons.insights_outlined,
                  title: context.tr('Progress'),
                  detail: context.tr('Your last seven days'),
                  onTap: () => context.push(Routes.progress),
                ),
                _Link(
                  icon: Icons.sms_outlined,
                  title: context.tr('Text messages'),
                  detail: context.tr('Daily summary and water reminders'),
                  onTap: () => context.push(Routes.sms),
                ),
                _Link(
                  icon: Icons.medical_services_outlined,
                  title: context.tr('Find a nutritionist'),
                  detail: context.tr('Coming soon'),
                  onTap: () => context.push(Routes.nutritionists),
                ),
                _Link(
                  icon: Icons.file_download_outlined,
                  title: context.tr('Export stats'),
                  detail: context.tr(
                    'Daily calories, water and activity as a spreadsheet',
                  ),
                  onTap: () => context.push(Routes.export),
                ),
                _Link(
                  icon: Icons.settings_outlined,
                  title: context.tr('Settings'),
                  detail: context.tr('Appearance, data and deletion'),
                  onTap: () => context.push(Routes.settings),
                ),
              ],
            ),
          ),
        if (account != null) ...[
          const SizedBox(height: 24),
          SecondaryButton(
            context.tr('Sign out'),
            icon: Icons.logout_rounded,
            onPressed: () => signOutWithConfirmation(context, ref, account),
          ),
        ],
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: context.palette.forest),
    title: Text(title),
    subtitle: Text(detail),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}
