import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/account_providers.dart';
import '../domain/account_info.dart';
import 'account_controller.dart';
import '../../../core/l10n/l10n.dart';

/// Keep a guest log by adding a verified email and password, sign in to an
/// existing account, or sign out.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key, this.initialSignIn = false});

  final bool initialSignIn;

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final email = TextEditingController(), password = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  AccountController get controller =>
      ref.read(accountControllerProvider(widget.initialSignIn).notifier);

  Future<void> signIn(AccountInfo account) async {
    final hasGuestLog =
        account.guest && ref.read(overviewProvider).value?.profile != null;
    if (hasGuestLog) {
      final proceed = await ConfirmationSheet.ask(
        context,
        title: context.tr('Open another account?'),
        message: context.tr(
          'This device will leave the guest log and open the existing account. Guest entries stay separate and can become inaccessible. Use guest upgrade to keep this log.',
        ),
        action: context.tr('Open existing account'),
      );
      if (!proceed || !mounted) return;
    }
    final done = await controller.signIn(email.text, password.text);
    password.clear();
    if (done && mounted) context.go(Routes.home);
  }

  Future<void> signOut() async {
    final yes = await ConfirmationSheet.ask(
      context,
      title: context.tr('Sign out?'),
      message: context.tr('You can reopen this account by signing in again.'),
      action: context.tr('Sign out'),
    );
    if (!yes || !mounted) return;
    final done = await controller.signOut();
    if (done && mounted) context.go(Routes.home);
  }

  Widget emailField(bool busy) => TextField(
    controller: email,
    enabled: !busy,
    keyboardType: TextInputType.emailAddress,
    maxLength: 254,
    autofillHints: const [AutofillHints.email],
    decoration: InputDecoration(
      labelText: context.tr('Email address'),
      counterText: '',
    ),
  );

  Widget passwordField(bool busy, {required bool isNew}) => TextField(
    controller: password,
    enabled: !busy,
    obscureText: true,
    maxLength: 128,
    autofillHints: [isNew ? AutofillHints.newPassword : AutofillHints.password],
    decoration: InputDecoration(
      labelText: context.tr('Password'),
      counterText: '',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final state = ref.watch(accountControllerProvider(widget.initialSignIn));
    return Standalone(
      title: context.tr('Account'),
      brand: true,
      body: demo
          ? PageScroll(
              children: [
                EmptyState(
                  context.tr('Local demo'),
                  context.tr(
                    'Configure a live Supabase project to sign in or keep a guest log across devices.',
                  ),
                  icon: Icons.person_outline,
                ),
              ],
            )
          : ref
                .watch(accountProvider)
                .when(
                  loading: () => const PageLoading(),
                  error: (e, _) => PageScroll(
                    children: [
                      ErrorState(
                        failureMessage(e),
                        retry: () => ref.invalidate(accountProvider),
                      ),
                    ],
                  ),
                  data: (account) => _body(account, state),
                ),
    );
  }

  /// Signing in to an existing account: on a wide window the picture and a
  /// line of welcome sit beside the form, and the form is centred; on a phone
  /// it is just the form.
  Widget _signInBody(AccountInfo account, AccountState state) {
    final busy = state.busy;
    final text = Theme.of(context).textTheme;
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(context.tr('Sign in'), style: text.displaySmall),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('Open the log linked to your permanent account.'),
          style: text.bodyLarge?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 28),
        if (state.error != null) ...[
          ErrorState(state.error!),
          const SizedBox(height: 16),
        ],
        if (state.notice != null) ...[
          Surface(child: Text(context.tr(state.notice!))),
          const SizedBox(height: 16),
        ],
        AutofillGroup(
          child: Column(
            children: [
              emailField(busy),
              const SizedBox(height: 16),
              passwordField(busy, isNew: false),
            ],
          ),
        ),
        const SizedBox(height: 28),
        PrimaryButton(
          context.tr('Sign in'),
          busy: busy,
          onPressed: () => signIn(account),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            onPressed: busy
                ? null
                : () {
                    password.clear();
                    // Opened straight to sign-in (from the welcome screen):
                    // go back to where it came from. Reached from the
                    // account options: return to them.
                    if (!widget.initialSignIn) {
                      controller.showSignIn(false);
                    } else if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(Routes.home);
                    }
                  },
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: Text(
              context.tr(
                widget.initialSignIn ? 'Back' : 'Back to account options',
              ),
            ),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth >= 860;
        return CenteredScroll(
          maxWidth: wide ? 1040 : 460,
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Stack(
                        alignment: Alignment.bottomLeft,
                        children: [
                          const FoodPicture(
                            editorial: true,
                            asset: 'assets/images/signin-hero.webp',
                            height: 520,
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(17),
                                ),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: .7),
                                  ],
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  28,
                                  72,
                                  28,
                                  28,
                                ),
                                child: Text(
                                  context.tr(
                                    'Your plate, right where you left it.',
                                  ),
                                  style: text.headlineSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 64),
                    Expanded(flex: 4, child: form),
                  ],
                )
              : form,
        );
      },
    );
  }

  Widget _body(AccountInfo account, AccountState state) {
    final busy = state.busy;
    final linkPending =
        account.pendingEmail != null && account.emailConfirmed == false;
    final canSetPassword = account.emailConfirmed && account.email != null;
    if (state.signingIn) return _signInBody(account, state);
    return PageScroll(
      children: [
        PageHeading(
          account.guest
              ? context.tr('Keep your guest log')
              : context.tr('Your account'),
          detail: account.guest
              ? context.tr(
                  'Verify an email, then set a password to keep the same log.',
                )
              : account.email,
        ),
        const SizedBox(height: 13),
        if (state.error != null) ...[
          ErrorState(state.error!),
          const SizedBox(height: 8),
        ],
        if (state.notice != null) ...[
          Surface(child: Text(context.tr(state.notice!))),
          const SizedBox(height: 8),
        ],
        ...[
          if (account.guest && !canSetPassword) ...[
            if (linkPending) ...[
              Surface(
                child: Text(
                  context.tr(
                    'Verification is pending for {p0}. Check your email, then return here.',
                    {'p0': account.pendingEmail},
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SecondaryButton(
                context.tr('Check verification'),
                onPressed: () => ref.invalidate(accountProvider),
              ),
            ],
            emailField(busy),
            const SizedBox(height: 8),
            PrimaryButton(
              linkPending
                  ? context.tr('Resend verification')
                  : context.tr('Link my email'),
              busy: busy,
              onPressed: () => controller.linkEmail(email.text),
            ),
          ],
          if (canSetPassword && !state.passwordSaved) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Use at least 10 characters and choose a unique password.',
              ),
            ),
            const SizedBox(height: 8),
            passwordField(busy, isNew: true),
            const SizedBox(height: 8),
            PrimaryButton(
              context.tr('Set account password'),
              busy: busy,
              onPressed: () async {
                final saved = await controller.setPassword(password.text);
                if (saved) password.clear();
              },
            ),
          ],
          const SizedBox(height: 9),
          if (account.guest)
            SecondaryButton(
              context.tr('Sign in to an existing account'),
              onPressed: busy ? null : () => controller.showSignIn(true),
            )
          else
            SecondaryButton(
              context.tr('Sign out'),
              onPressed: busy ? null : signOut,
            ),
        ],
      ],
    );
  }
}
