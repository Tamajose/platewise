import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/widgets/widgets.dart';
import '../../../core/theme/plate_theme.dart';
import '../data/onboarding_providers.dart';
import '../../../core/l10n/l10n.dart';

/// Builds the profile form. The app supplies it, because the form belongs to
/// the profile feature and features cannot import each other.
typedef ProfileFormBuilder = Widget Function(VoidCallback onSaved);

/// The first screen for a new person: what PlateWise is for, and a way to set
/// up a profile or, in demo mode, explore a sample day.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, required this.profileForm});

  final ProfileFormBuilder profileForm;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool form = false, busy = false;
  String? error;

  Future<void> sample() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(onboardingRepositoryProvider).startSampleDay();
      ref.invalidate(overviewProvider);
      await ref.read(overviewProvider.future);
      if (mounted) context.go(Routes.today);
    } on Object catch (e) {
      if (mounted) setState(() => error = failureMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watching the overview opens the private session in the background, so
    // saving a profile works even right after the account was deleted.
    ref.watch(overviewProvider);
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final offersSample = ref
        .watch(onboardingRepositoryProvider)
        .offersSampleDay;
    final heading = PageHeading(
      context.tr("Know what's on your plate before you eat it."),
      detail: context.tr(
        'Compare portions and calorie ranges. Review each estimate before saving it to your daily log.',
      ),
      prominent: true,
    );
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          ErrorState(error!, retry: sample),
          const SizedBox(height: 8),
        ],
        PrimaryButton(
          context.tr('Try it for free'),
          icon: Icons.arrow_forward_rounded,
          onPressed: busy ? null : () => setState(() => form = true),
        ),
        const SizedBox(height: 8),
        if (offersSample)
          SecondaryButton(
            context.tr('Explore a sample day'),
            onPressed: busy ? null : sample,
          )
        else
          TextButton(
            onPressed: () => context.push(Routes.signIn),
            child: Text(context.tr('Sign in to an existing account')),
          ),
        if (busy) LoadingState(context.tr('Opening sample day…')),
        const SizedBox(height: 14),
        const Align(alignment: Alignment.centerLeft, child: LanguageToggle()),
        const SizedBox(height: 14),
        const DisclaimerNotice(),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(),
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
      body: form
          ? widget.profileForm(() => context.go(Routes.today))
          : PageScroll(
              maxWidth: 1080,
              children: [
                LayoutBuilder(
                  builder: (context, size) {
                    final wide =
                        size.maxWidth >= 745 &&
                        MediaQuery.textScalerOf(context).scale(14) <= 20;
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 400,
                                    ),
                                    child: heading,
                                  ),
                                ),
                                const SizedBox(height: 25),
                                actions,
                              ],
                            ),
                          ),
                          const SizedBox(width: 42),
                          const Expanded(
                            flex: 5,
                            child: FoodPicture(editorial: true, height: 420),
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        const SizedBox(height: 18),
                        actions,
                        const SizedBox(height: 16),
                        const FoodPicture(editorial: true, height: 203),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 38),
                SectionTitle(
                  context.tr('Plans'),
                  detail: context.tr(
                    'Planned for a later release. Nothing is charged today.',
                  ),
                ),
                const SizedBox(height: 12),
                const _PlanCards(),
              ],
            ),
    );
  }
}

class _PlanCards extends StatelessWidget {
  const _PlanCards();

  static const plans = [
    (
      'Free',
      0,
      [
        '2 food photo scans',
        'Manual food and calorie logging',
        'Daily calorie estimate',
      ],
    ),
    (
      'Plus',
      100,
      [
        '4 food photo scans',
        'Food and water logging',
        'Weekly progress charts',
      ],
    ),
    (
      'Premium',
      500,
      [
        'Unlimited food photo scans',
        'Unlimited menu scans',
        'Compare menu dishes',
        'Weekly progress and CSV export',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) {
        final cards = [
          for (final (name, price, features) in plans)
            Surface(
              color: name == 'Plus'
                  ? context.palette.sage
                  : context.palette.surface,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(name),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 5,
                    children: [
                      Text(
                        '৳${context.number(price)}',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      Text(
                        context.tr('per month'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  for (final feature in features)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: context.palette.forest,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(context.tr(feature))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ];
        if (size.maxWidth < 750 ||
            MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: cards,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [for (final card in cards) Expanded(child: card)],
          ),
        );
      },
    );
  }
}
