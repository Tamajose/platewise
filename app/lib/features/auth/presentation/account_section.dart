import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/widgets/widgets.dart';
import '../data/account_providers.dart';
import '../domain/account_info.dart';
import 'account_controller.dart';

/// The account card on the settings page: who is signed in, how to manage the
/// account, and how to sign out.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  Future<void> signOut(
    BuildContext context,
    WidgetRef ref,
    AccountInfo account,
  ) async {
    final yes = await ConfirmationSheet.ask(
      context,
      title: context.tr('Sign out?'),
      message: account.guest
          ? context.tr(
              'This is a guest log. Without a linked email it cannot be reopened after you sign out. Link an email first to keep it.',
            )
          : context.tr('You can reopen this account by signing in again.'),
      action: context.tr('Sign out'),
      danger: account.guest,
    );
    if (!yes || !context.mounted) return;
    final done = await ref
        .read(accountControllerProvider(false).notifier)
        .signOut();
    // Nothing of the old account is left to show, so go straight to the
    // welcome screen, which the gate would choose anyway.
    if (done && context.mounted) context.go(Routes.welcome);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final style = Theme.of(context).textTheme;
    if (demo) {
      return Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(context.tr('Account')),
            const SizedBox(height: 6),
            Text(context.tr('Changes stay on this device in demo mode.')),
          ],
        ),
      );
    }
    final state = ref.watch(accountControllerProvider(false));
    return ref
        .watch(accountProvider)
        .when(
          loading: () => Surface(
            child: LoadingState(context.tr('Checking your account…')),
          ),
          error: (e, _) => ErrorState(
            failureMessage(e),
            retry: () => ref.invalidate(accountProvider),
          ),
          data: (account) => Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(context.tr('Account')),
                const SizedBox(height: 6),
                Text(
                  account.guest
                      ? context.tr('Guest')
                      : account.email ?? context.tr('Signed in'),
                  style: style.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  account.guest
                      ? context.tr(
                          'Add an email to keep this log on any device.',
                        )
                      : context.tr('Email and password'),
                ),
                if (state.error != null) ...[
                  const SizedBox(height: 8),
                  ErrorState(state.error!),
                ],
                const SizedBox(height: 10),
                SecondaryButton(
                  account.guest
                      ? context.tr('Keep this log')
                      : context.tr('Manage account'),
                  icon: Icons.manage_accounts_outlined,
                  onPressed: () async {
                    await context.push(Routes.account);
                    if (context.mounted) ref.invalidate(accountProvider);
                  },
                ),
                const SizedBox(height: 8),
                SecondaryButton(
                  context.tr('Sign out'),
                  icon: Icons.logout_rounded,
                  onPressed: state.busy
                      ? null
                      : () => signOut(context, ref, account),
                ),
              ],
            ),
          ),
        );
  }
}
