import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import '../onboarding/profile_form.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool busy = false;
  String? error;
  Future<void> work(
    Future<void> Function(PlateRepository) action, {
    String? success,
    bool leave = false,
  }) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action(ref.read(repositoryProvider));
      if (!mounted) return;
      ref.invalidate(overviewProvider);
      if (success != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(success)));
      }
      if (leave) context.go('/');
    } on Object catch (e) {
      if (mounted) {
        setState(() => error = visibleError(e));
        ref.invalidate(overviewProvider);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> erase({
    required bool account,
    required bool demo,
    required bool pending,
  }) async {
    final proceed =
        pending ||
        await ConfirmationSheet.ask(
          context,
          title: account
              ? 'Delete your account?'
              : demo
              ? 'Clear this demo?'
              : 'Delete your app data?',
          message: account
              ? 'This permanently removes your profile, logs, corrections, photos and sign-in identity.'
              : demo
              ? 'This removes the profile and all local demo logs on this device.'
              : 'This removes your profile, logs, corrections and photos. Your sign-in identity stays available.',
          action: account ? 'Delete account' : 'Delete data',
          danger: true,
        );
    if (proceed && mounted) {
      await work(
        (repository) => repository.eraseData(account: account),
        success: account ? 'Account deleted' : 'Data deleted',
        leave: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(repositoryProvider).demo;
    final capability = ref.watch(capabilitiesProvider).value;
    return Standalone(
      title: 'Settings',
      body: ref
          .watch(overviewProvider)
          .when(
            loading: () =>
                const PageScroll(children: [LoadingState('Loading settings…')]),
            error: (e, _) => PageScroll(
              children: [
                ErrorState(
                  visibleError(e),
                  retry: () => ref.invalidate(overviewProvider),
                ),
              ],
            ),
            data: (value) {
              final profile = value.profile;
              return PageScroll(
                children: [
                  const PageHeading('Profile & privacy'),
                  const SizedBox(height: 14),
                  if (error != null) ...[
                    ErrorState(error!),
                    const SizedBox(height: 10),
                  ],
                  if (busy) const LoadingState('Working on your request…'),
                  if (value.deletionPending) ...[
                    const ErrorState(
                      'Deletion is pending. Resume the request to remove any remaining data.',
                    ),
                    const SizedBox(height: 9),
                    PrimaryButton(
                      value.deletionAccount
                          ? 'Resume account deletion'
                          : 'Resume data deletion',
                      busy: busy,
                      onPressed: () => erase(
                        account: value.deletionAccount,
                        demo: demo,
                        pending: true,
                      ),
                    ),
                  ] else ...[
                    if (profile != null) ...[
                      Surface(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionTitle('Profile'),
                            const SizedBox(height: 8),
                            Text(
                              'BMI ${profile.bmi.toStringAsFixed(1)} · ${profile.zone}',
                            ),
                            Text(
                              profile.target == null
                                  ? 'No calorie target'
                                  : 'Daily target ${number(profile.target!)} kcal',
                            ),
                            Text(
                              'Water goal ${number(profile.waterGoal)} ml · ${profile.units == 'us' ? 'US' : 'Metric'} units',
                            ),
                            const SizedBox(height: 9),
                            const DisclaimerNotice(
                              text: 'BMI is a screening measure. PlateWise does not give medical advice.',
                            ),
                            const SizedBox(height: 9),
                            SecondaryButton(
                              'Edit profile and goals',
                              onPressed: () => context.push('/profile'),
                            ),
                            TextButton(
                              onPressed: () => context.push('/energy'),
                              child: const Text('Estimate adult energy needs'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Surface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionTitle('Account'),
                          const SizedBox(height: 6),
                          Text(
                            demo ? 'Changes stay on this device in demo mode.' : 'Keep the same guest ID when adding a verified email and password.',
                          ),
                          if (!demo)
                            TextButton(
                              onPressed: () => context.push('/account'),
                              child: const Text('Manage account'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Surface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionTitle('Language'),
                          const SizedBox(height: 5),
                          const Text('App interface: English'),
                          Text(
                            'Bangla text analysis: ${capability?.banglaText == true ? 'enabled by this deployment' : 'unavailable'}',
                          ),
                          Text(
                            'Bangla speech: ${capability?.banglaSpeech == true ? 'enabled by this deployment' : 'unavailable'}',
                          ),
                          const Text(
                            'You can type Bangla food names in manual entry.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Surface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionTitle('Data and privacy'),
                          const SizedBox(height: 7),
                          Text(
                            demo
                                ? 'Demo data is stored locally in this app. Use sample information.'
                                : 'Meals and photos stay private to your account. Live analysis sends the selected input to the configured provider. Avoid personal information in photos, recordings and descriptions.',
                          ),
                          const SizedBox(height: 6),
                          if (!demo && profile != null) ...[
                            SwitchListTile(
                              value: profile.correctionConsent,
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Allow correction contributions',
                              ),
                              subtitle: const Text(
                                'Opt in to submit a curated food, portion and range. Turning it off removes your queued contributions.',
                              ),
                              onChanged: busy
                                  ? null
                                  : (enabled) => work(
                                      (repo) => repo.shareConsent(enabled),
                                    ),
                            ),
                            if (profile.correctionConsent)
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => context.push('/correction'),
                                child: const Text('Submit a food correction'),
                              ),
                          ],
                          if (value.pendingAssets > 0)
                            SecondaryButton(
                              'Retry photo cleanup',
                              onPressed: busy
                                  ? null
                                  : () => work(
                                      (repo) => repo.retryMediaCleanup(),
                                    ),
                            ),
                          const SizedBox(height: 7),
                          if (!demo)
                            const Text(
                              'Unconfirmed photos are eligible for cleanup after 24 hours. Raw recordings are processed in memory. Provider logs and backups follow their retention policies.',
                            ),
                          const SizedBox(height: 9),
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => erase(
                                    account: false,
                                    demo: demo,
                                    pending: false,
                                  ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: PlateColors.red,
                            ),
                            child: Text(
                              demo ? 'Clear demo data' : 'Delete app data',
                            ),
                          ),
                          if (!demo)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => erase(
                                      account: true,
                                      demo: false,
                                      pending: false,
                                    ),
                              style: TextButton.styleFrom(
                                foregroundColor: PlateColors.red,
                              ),
                              child: const Text('Delete account'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Surface(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Credits and licenses'),
                        subtitle: const Text(
                          'Team, datasets and open-source libraries',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/credits'),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
    );
  }
}

class ProfileSettings extends ConsumerWidget {
  const ProfileSettings({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Standalone(
    title: 'Profile',
    body: ref
        .watch(overviewProvider)
        .when(
          loading: () => const LoadingState('Loading profile…'),
          error: (e, _) => PageScroll(
            children: [
              ErrorState(
                visibleError(e),
                retry: () => ref.invalidate(overviewProvider),
              ),
            ],
          ),
          data: (value) => ProfileForm(
            initial: value.profile,
            onSaved: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/today');
              }
            },
          ),
        ),
  );
}

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});
  @override
  Widget build(BuildContext context) => Standalone(
    title: 'Credits and licenses',
    body: PageScroll(
      children: [
        const PageHeading('PlateWise contributors'),
        const SizedBox(height: 10),
        const Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Mahdeen Mannaf · Product design and UX'),
              Text('Tanvir Mahmud Hossain · Flutter development'),
              Text('Juhan Ahmed · AI and backend'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const SectionTitle('Assets and data'),
        const SizedBox(height: 5),
        const Text(
          'Inter and Noto Sans Bengali are licensed under the SIL Open Font License. The introductory meal image was generated for PlateWise. Suggested nearby meals and venues are fictional. Optional map tiles are © OpenStreetMap contributors.',
        ),
        const SizedBox(height: 10),
        const Text(
          'Live deployments can configure OpenAI models for structured meal estimates and transcription. The source repository includes the model, data and library attribution inventory.',
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          'Open-source notices',
          onPressed: () =>
              showLicensePage(context: context, applicationName: 'PlateWise'),
        ),
      ],
    ),
  );
}

class CorrectionScreen extends ConsumerStatefulWidget {
  const CorrectionScreen({super.key});
  @override
  ConsumerState<CorrectionScreen> createState() => _CorrectionScreenState();
}

class _CorrectionScreenState extends ConsumerState<CorrectionScreen> {
  final form = GlobalKey<FormState>();
  final quantity = TextEditingController(),
      low = TextEditingController(),
      high = TextEditingController();
  final id = ids.v4();
  String food = 'rice';
  String? error;
  bool busy = false;
  @override
  void dispose() {
    quantity.dispose();
    low.dispose();
    high.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final range = CalorieRange(
      int.parse(low.text.trim()),
      int.parse(high.text.trim()),
    );
    if (range.low > range.high) {
      setState(
        () => error = 'The high estimate must be at least the low estimate.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(repositoryProvider).submitCorrection(id, (
        food: food,
        grams: int.parse(quantity.text.trim()),
        range: range,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Correction submitted for review')),
        );
        context.pop();
      }
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Standalone(
    title: 'Share a correction',
    body: Form(
      key: form,
      child: PageScroll(
        children: [
          const PageHeading(
            'Food correction',
            detail: 'Submit a known portion and calorie range for review. Photos and personal notes stay in your log.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: food,
            decoration: const InputDecoration(labelText: 'Food'),
            items: [
              for (final option in [
                'rice',
                'dal',
                'egg',
                'chana',
                'roti',
                'khichuri',
              ])
                DropdownMenuItem(value: option, child: Text(option)),
            ],
            onChanged: busy ? null : (value) => setState(() => food = value!),
          ),
          const SizedBox(height: 8),
          for (final field in [
            (quantity, 'Portion (g)', 1, 3000),
            (low, 'Low estimate (kcal)', 0, 6000),
            (high, 'High estimate (kcal)', 0, 6000),
          ]) ...[
            TextFormField(
              controller: field.$1,
              decoration: InputDecoration(labelText: field.$2),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v!.trim());
                return n == null || n < field.$3 || n > field.$4
                    ? 'Enter ${field.$3}–${field.$4}.'
                    : null;
              },
            ),
            const SizedBox(height: 8),
          ],
          if (error != null) ...[ErrorState(error!), const SizedBox(height: 8)],
          PrimaryButton('Submit for review', onPressed: submit, busy: busy),
        ],
      ),
    ),
  );
}
