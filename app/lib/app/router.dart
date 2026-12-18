import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/l10n.dart';
import '../core/presentation/review_args.dart';
import '../core/presentation/routes.dart';
import '../core/widgets/widgets.dart';
import '../features/auth/presentation/account_screen.dart';
import '../features/auth/presentation/account_section.dart';
import '../features/auth/presentation/me_screen.dart';
import '../features/comparison/presentation/decide_screen.dart';
import '../features/comparison/presentation/menu_review_args.dart';
import '../features/comparison/presentation/menu_review_screen.dart';
import '../features/meal_logging/presentation/capture_screen.dart';
import '../features/meal_logging/presentation/review_screen.dart';
import '../features/nearby/presentation/nearby_screen.dart';
import '../features/onboarding/presentation/plans_screen.dart';
import '../features/onboarding/presentation/welcome_screen.dart';
import '../features/profile/presentation/profile_form.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/settings/presentation/correction_screen.dart';
import '../features/settings/presentation/export_screen.dart';
import '../features/sms/presentation/sms_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/today/presentation/today_screen.dart';
import '../features/water/presentation/water_quick_add.dart';
import '../features/journey/presentation/journey_screen.dart';
import '../features/nutritionists/presentation/nutritionists_screen.dart';
import '../features/weekly/presentation/progress_screen.dart';
import '../features/water/presentation/water_screen.dart';
import 'branch_stack.dart';
import 'gate.dart';
import 'shell.dart';

/// Maps each route path to a screen. Screens navigate by path, so this is the
/// one place that knows which feature shows what.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const AppGate()),
      GoRoute(
        path: Routes.welcome,
        builder: (_, _) => WelcomeScreen(
          profileForm: (onSaved) => ProfileForm(onSaved: onSaved),
        ),
      ),
      GoRoute(path: Routes.plans, builder: (_, _) => const PlansScreen()),
      // Each main screen is a branch that stays alive while another is open,
      // so switching keeps scroll position and typed text, and eases between
      // screens instead of cutting.
      StatefulShellRoute(
        builder: (_, _, shell) => AppShell(shell),
        navigatorContainerBuilder: (_, shell, children) =>
            BranchStack(currentIndex: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.today,
                builder: (_, _) => TodayScreen(
                  waterQuickAdd: (log, goal) =>
                      WaterQuickAdd(log, goal, compact: true),
                  burned: (_) => const JourneyView(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.decide,
                builder: (_, _) => const DecideScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.nearby,
                builder: (_, _) => const NearbyScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.me, builder: (_, _) => const MeScreen()),
            ],
          ),
          // The wide layout lists these in the sidebar beside the four tabs,
          // so they share its shell and the sidebar stays put. On a phone
          // they are reached from Today and You and open with a back arrow.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.progress,
                builder: (context, _) => Standalone(
                  title: context.tr('Progress'),
                  body: const ProgressScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.sms, builder: (_, _) => const SmsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.profile,
                builder: (_, _) =>
                    ProfileScreen(account: () => const AccountSection()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.nutritionists,
                builder: (context, _) => Standalone(
                  title: context.tr('Nutritionists'),
                  body: const NutritionistsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.export,
                builder: (_, _) => const ExportScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.menuReview,
        redirect: (_, state) =>
            state.extra is MenuReviewArgs ? null : Routes.decide,
        builder: (_, state) => MenuReviewScreen(state.extra! as MenuReviewArgs),
      ),
      GoRoute(path: Routes.log, builder: (_, _) => const CaptureScreen()),
      GoRoute(
        path: Routes.review,
        redirect: (_, state) => state.extra is ReviewArgs ? null : Routes.today,
        builder: (_, state) => ReviewScreen(state.extra! as ReviewArgs),
      ),
      GoRoute(path: Routes.water, builder: (_, _) => const WaterScreen()),
      GoRoute(
        path: Routes.correction,
        builder: (_, _) => const CorrectionScreen(),
      ),
      GoRoute(
        path: Routes.account,
        builder: (_, state) => AccountScreen(
          initialSignIn: state.uri.queryParameters['mode'] == 'signin',
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
