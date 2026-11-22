import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/repository.dart';
import '../../core/widgets/plate_widgets.dart';
import '../weekly/progress_models.dart';

final accountProvider = FutureProvider.autoDispose<AccountInfo>(
  (ref) => ref.watch(repositoryProvider).account(),
);

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key, this.initialSignIn = false});
  final bool initialSignIn;
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final email = TextEditingController(), password = TextEditingController();
  late bool signingIn = widget.initialSignIn;
  bool busy = false, passwordReady = false;
  String? error, notice;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> run(
    Future<void> Function() operation, {
    String? success,
    bool leave = false,
  }) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      await operation();
      if (!mounted) return;
      password.clear();
      if (leave) {
        ref.invalidate(overviewProvider);
        ref.invalidate(capabilitiesProvider);
        context.go('/');
        return;
      }
      ref.invalidate(accountProvider);
      setState(() => notice = success);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool get validEmail =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim());
  Widget emailField() => TextField(
    controller: email,
    enabled: !busy,
    keyboardType: TextInputType.emailAddress,
    maxLength: 254,
    autofillHints: const [AutofillHints.email],
    decoration: const InputDecoration(
      labelText: 'Email address',
      counterText: '',
    ),
  );
  Widget passwordField({required bool newPassword}) => TextField(
    controller: password,
    enabled: !busy,
    obscureText: true,
    maxLength: 128,
    autofillHints: [
      newPassword ? AutofillHints.newPassword : AutofillHints.password,
    ],
    decoration: const InputDecoration(labelText: 'Password', counterText: ''),
  );
  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(repositoryProvider);
    return Standalone(
      title: 'Account',
      body: repository.demo
          ? const PageScroll(
              children: [
                EmptyState(
                  'Local demo',
                  'Configure a live Supabase project to sign in or keep a guest log across devices.',
                  icon: Icons.person_outline,
                ),
              ],
            )
          : ref
                .watch(accountProvider)
                .when(
                  loading: () => const PageScroll(
                    children: [LoadingState('Checking your account…')],
                  ),
                  error: (e, _) => PageScroll(
                    children: [
                      ErrorState(
                        visibleError(e),
                        retry: () => ref.invalidate(accountProvider),
                      ),
                    ],
                  ),
                  data: (account) {
                    final linkPending =
                        account.pendingEmail != null &&
                        account.emailConfirmed == false;
                    final canSetPassword =
                        account.emailConfirmed && account.email != null;
                    return PageScroll(
                      children: [
                        PageHeading(
                          signingIn
                              ? 'Sign in to PlateWise'
                              : account.guest
                              ? 'Keep your guest log'
                              : 'Your account',
                          detail: signingIn
                              ? 'Open the log linked to your permanent account.'
                              : account.guest
                              ? 'Verify an email, then set a password to keep the same log.'
                              : account.email,
                        ),
                        const SizedBox(height: 13),
                        if (error != null) ...[
                          ErrorState(error!),
                          const SizedBox(height: 8),
                        ],
                        if (notice != null) ...[
                          Surface(child: Text(notice!)),
                          const SizedBox(height: 8),
                        ],
                        if (signingIn) ...[
                          AutofillGroup(
                            child: Column(
                              children: [
                                emailField(),
                                const SizedBox(height: 8),
                                passwordField(newPassword: false),
                              ],
                            ),
                          ),
                          const SizedBox(height: 11),
                          PrimaryButton(
                            'Sign in',
                            busy: busy,
                            onPressed: () async {
                              if (!validEmail || password.text.isEmpty) {
                                setState(
                                  () => error =
                                      'Enter your account email and password.',
                                );
                                return;
                              }
                              final hasGuestLog =
                                  account.guest &&
                                  ref.read(overviewProvider).value?.profile !=
                                      null;
                              if (hasGuestLog) {
                                final proceed = await ConfirmationSheet.ask(
                                  context,
                                  title: 'Open another account?',
                                  message: 'This device will leave the guest log and open the existing account. Guest entries stay separate and can become inaccessible. Use guest upgrade to keep this log.',
                                  action: 'Open existing account',
                                );
                                if (!proceed || !mounted) return;
                              }
                              await run(
                                () => repository.signIn(
                                  email.text.trim(),
                                  password.text,
                                ),
                                leave: true,
                              );
                            },
                          ),
                          SecondaryButton(
                            'Back to account options',
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    signingIn = false;
                                    error = null;
                                    password.clear();
                                  }),
                          ),
                        ] else ...[
                          if (account.guest && !canSetPassword) ...[
                            if (linkPending) ...[
                              Surface(
                                child: Text(
                                  'Verification is pending for ${account.pendingEmail}. Check your email, then return here.',
                                ),
                              ),
                              const SizedBox(height: 8),
                              SecondaryButton(
                                'Check verification',
                                onPressed: () =>
                                    ref.invalidate(accountProvider),
                              ),
                            ],
                            emailField(),
                            const SizedBox(height: 8),
                            PrimaryButton(
                              linkPending
                                  ? 'Resend verification'
                                  : 'Link my email',
                              busy: busy,
                              onPressed: () {
                                if (!validEmail) {
                                  setState(
                                    () =>
                                        error = 'Enter a valid email address.',
                                  );
                                  return;
                                }
                                run(
                                  () => repository.linkEmail(email.text.trim()),
                                  success: 'Email link requested. If verification is enabled, check your inbox before setting a password.',
                                );
                              },
                            ),
                          ],
                          if (canSetPassword && !passwordReady) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Use at least 10 characters and choose a unique password.',
                            ),
                            const SizedBox(height: 8),
                            passwordField(newPassword: true),
                            const SizedBox(height: 8),
                            PrimaryButton(
                              'Set account password',
                              busy: busy,
                              onPressed: () {
                                if (password.text.length < 10) {
                                  setState(
                                    () => error = 'Use at least 10 characters.',
                                  );
                                  return;
                                }
                                run(
                                  () async {
                                    await repository.setPassword(password.text);
                                    if (mounted) {
                                      setState(() => passwordReady = true);
                                    }
                                  },
                                  success: 'Password saved. You can sign in with this email and access the same log.',
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 9),
                          if (account.guest)
                            SecondaryButton(
                              'Sign in to an existing account',
                              onPressed: busy
                                  ? null
                                  : () => setState(() {
                                      signingIn = true;
                                      error = null;
                                    }),
                            ),
                          if (!account.guest)
                            SecondaryButton(
                              'Sign out',
                              onPressed: busy
                                  ? null
                                  : () async {
                                      if (await ConfirmationSheet.ask(
                                            context,
                                            title: 'Sign out?',
                                            message: 'You can reopen this account by signing in again.',
                                            action: 'Sign out',
                                          ) &&
                                          mounted) {
                                        await run(
                                          repository.signOut,
                                          leave: true,
                                        );
                                      }
                                    },
                            ),
                        ],
                      ],
                    );
                  },
                ),
    );
  }
}
