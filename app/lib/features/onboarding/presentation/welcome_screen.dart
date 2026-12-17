import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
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
    Widget actions() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          ErrorState(error!, retry: sample),
          const SizedBox(height: 12),
        ],
        PrimaryButton(
          context.tr('Try it for free'),
          icon: Icons.arrow_forward_rounded,
          onPressed: busy ? null : () => setState(() => form = true),
        ),
        const SizedBox(height: 14),
        if (offersSample)
          SecondaryButton(
            context.tr('Explore a sample day'),
            onPressed: busy ? null : sample,
          )
        else
          SecondaryButton(
            context.tr('Sign in to an existing account'),
            onPressed: () => context.push(Routes.signIn),
          ),
        if (busy) LoadingState(context.tr('Opening sample day…')),
        const SizedBox(height: 14),
        SecondaryButton(
          context.tr('See plans'),
          onPressed: () => context.push(Routes.plans),
        ),
        const SizedBox(height: 22),
        const DisclaimerNotice(),
      ],
    );
    return PopScope(
      canPop: !form,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => form = false);
      },
      child: Scaffold(
        appBar: PlateAppBar(
          leading: form
              ? IconButton(
                  tooltip: context.tr('Back'),
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => setState(() => form = false),
                )
              : null,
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
            : LayoutBuilder(
                builder: (context, size) {
                  final wide =
                      size.maxWidth >= 745 &&
                      MediaQuery.textScalerOf(context).scale(14) <= 20;
                  final detail = Text(
                    context.tr(
                      'Compare portions and calorie ranges. Review each estimate before saving it to your daily log.',
                    ),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: context.palette.muted,
                      fontSize: wide ? 18 : null,
                    ),
                  );
                  if (!wide) {
                    return PageScroll(
                      children: [
                        _Headline(large: false),
                        const SizedBox(height: 10),
                        detail,
                        const SizedBox(height: 20),
                        const FoodPicture(editorial: true, height: 220),
                        const SizedBox(height: 22),
                        actions(),
                      ],
                    );
                  }
                  // On a wide window the text and the picture share the whole
                  // height, centred, instead of hugging the top.
                  final pictureHeight = (size.maxHeight - 140).clamp(
                    420.0,
                    640.0,
                  );
                  return CenteredScroll(
                    maxWidth: 1240,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Headline(large: true),
                              const SizedBox(height: 18),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 480,
                                ),
                                child: detail,
                              ),
                              const SizedBox(height: 36),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 480,
                                ),
                                child: actions(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 64),
                        Expanded(
                          flex: 6,
                          child: FoodPicture(
                            editorial: true,
                            height: pictureHeight,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// The welcome headline, one phrase to a line, with the two words that carry
/// it picked out in the accent colour and a heavier weight. The translation
/// sets the line breaks and wraps the emphasised words in asterisks, so each
/// language can order the sentence its own way.
class _Headline extends StatelessWidget {
  const _Headline({required this.large});

  final bool large;

  static const _source = "*Know*\nwhat's on your plate\n*before*\nyou eat it.";

  @override
  Widget build(BuildContext context) {
    final text = context.tr(_source);
    final base = Theme.of(context).textTheme.displayMedium
        ?.copyWith(fontSize: large ? 64 : null, height: large ? 1.08 : null);
    final spans = <InlineSpan>[];
    final parts = text.split('*');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(
        i.isOdd
            ? TextSpan(
                text: parts[i],
                style: TextStyle(
                  color: context.palette.forest,
                  fontWeight: FontWeight.w800,
                ),
              )
            : TextSpan(text: parts[i]),
      );
    }
    return Semantics(
      container: true,
      header: true,
      label: text.replaceAll('*', '').replaceAll('\n', ' '),
      child: ExcludeSemantics(
        child: Text.rich(TextSpan(children: spans), style: base),
      ),
    );
  }
}
