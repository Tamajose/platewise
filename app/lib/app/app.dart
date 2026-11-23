import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/networking/repository.dart';
import '../core/theme/plate_theme.dart';
import '../core/widgets/plate_widgets.dart';
import '../features/auth/account.dart';
import '../features/comparison/decide.dart';
import '../features/dashboard/today.dart';
import '../features/hydration/water.dart';
import '../features/meal_logging/capture.dart';
import '../features/meal_logging/review.dart';
import '../features/nearby/nearby.dart';
import '../features/onboarding/profile_form.dart';
import '../features/settings/energy.dart';
import '../features/settings/settings.dart';
import '../features/weekly/progress.dart';

const _destinations = [
  (
    path: '/today',
    label: 'Today',
    icon: Icons.today_outlined,
    selected: Icons.today_rounded,
  ),
  (
    path: '/decide',
    label: 'Decide',
    icon: Icons.compare_arrows_rounded,
    selected: Icons.compare_arrows_rounded,
  ),
  (
    path: '/nearby',
    label: 'Nearby',
    icon: Icons.place_outlined,
    selected: Icons.place_rounded,
  ),
  (
    path: '/progress',
    label: 'Progress',
    icon: Icons.insights_outlined,
    selected: Icons.insights,
  ),
];
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const AppGate()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      ShellRoute(
        builder: (_, state, child) =>
            AppShell(path: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/today', builder: (_, _) => const TodayScreen()),
          GoRoute(path: '/decide', builder: (_, _) => const DecideScreen()),
          GoRoute(path: '/nearby', builder: (_, _) => const NearbyScreen()),
          GoRoute(path: '/progress', builder: (_, _) => const ProgressScreen()),
        ],
      ),
      GoRoute(
        path: '/menu-review',
        redirect: (_, state) =>
            state.extra is MenuReviewArgs ? null : '/decide',
        builder: (_, state) => MenuReviewScreen(state.extra! as MenuReviewArgs),
      ),
      GoRoute(path: '/log', builder: (_, _) => const CaptureScreen()),
      GoRoute(
        path: '/review',
        redirect: (_, state) => state.extra is ReviewArgs ? null : '/today',
        builder: (_, state) => ReviewScreen(state.extra! as ReviewArgs),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileSettings()),
      GoRoute(path: '/water', builder: (_, _) => const WaterScreen()),
      GoRoute(path: '/energy', builder: (_, _) => const EnergyScreen()),
      GoRoute(path: '/credits', builder: (_, _) => const CreditsScreen()),
      GoRoute(path: '/correction', builder: (_, _) => const CorrectionScreen()),
      GoRoute(
        path: '/account',
        builder: (_, state) => AccountScreen(
          initialSignIn: state.uri.queryParameters['mode'] == 'signin',
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class PlateWiseApp extends ConsumerStatefulWidget {
  const PlateWiseApp({super.key});
  @override
  ConsumerState<PlateWiseApp> createState() => _PlateWiseAppState();
}

class _PlateWiseAppState extends ConsumerState<PlateWiseApp>
    with WidgetsBindingObserver {
  StreamSubscription<Object?>? session;
  Timer? timer;
  String? userId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final repository = ref.read(repositoryProvider);
    if (repository is LiveRepository) {
      userId = repository.client.auth.currentUser?.id;
      session = repository.client.auth.onAuthStateChange.listen(
        (change) {
          final next = change.session?.user.id;
          if (next == userId || !mounted) return;
          final previous = userId;
          userId = next;
          if (previous == null && next != null) return;
          ref.invalidate(overviewProvider);
          ref.invalidate(capabilitiesProvider);
          ref.invalidate(accountProvider);
          ref.read(routerProvider).go('/');
        },
        onError: (Object _) {
          /* API requests surface session renewal errors. */
        },
      );
    }
    timer = Timer.periodic(const Duration(minutes: 1), (_) => checkDay());
  }

  void checkDay() {
    final cached = ref.read(overviewProvider).value;
    if (cached == null || cached.profile == null) return;
    if (dayKey(localTime(DateTime.now(), cached.zone)) !=
        dayKey(cached.todayDate)) {
      ref.invalidate(overviewProvider);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) checkDay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    session?.cancel();
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'PlateWise',
    debugShowCheckedModeBanner: false,
    theme: plateTheme(),
    routerConfig: ref.watch(routerProvider),
  );
}

class AppGate extends ConsumerWidget {
  const AppGate({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(overviewProvider);
    if (state.hasValue && !state.isLoading && !state.hasError) {
      final value = state.value!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(
            value.deletionPending
                ? '/settings'
                : value.profile == null
                ? '/welcome'
                : '/today',
          );
        }
      });
    }
    return Scaffold(
      appBar: AppBar(title: const Wordmark()),
      body: PageScroll(
        children: [
          if (state.hasError)
            ErrorState(
              visibleError(state.error!),
              retry: () => ref.invalidate(overviewProvider),
            )
          else
            const LoadingState('Opening PlateWise…'),
        ],
      ),
    );
  }
}

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(repositoryProvider).demo;
    final current = ref.watch(overviewProvider);
    final data = current.value;
    final redirect =
        data != null && (data.profile == null || data.deletionPending);
    if (redirect) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(data.deletionPending ? '/settings' : '/welcome');
        }
      });
    }
    final wide =
        MediaQuery.sizeOf(context).width >= 1000 &&
        MediaQuery.textScalerOf(context).scale(14) <= 20;
    final selected = _destinations
        .indexWhere((item) => item.path == path)
        .clamp(0, _destinations.length - 1);
    void go(int index) => context.go(_destinations[index].path);

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              title: const Wordmark(),
              actions: [
                if (demo) const Center(child: IndicatorTag('Demo mode')),
                const SizedBox(width: 5),
                Padding(
                  padding: const EdgeInsets.only(right: 9),
                  child: IconButton(
                    onPressed: () => context.push('/settings'),
                    tooltip: 'Settings and profile',
                    icon: const Icon(Icons.account_circle_outlined),
                  ),
                ),
              ],
            ),
      body: Row(
        children: [
          if (wide) ...[
            SafeArea(
              right: false,
              child: NavigationRail(
                extended: true,
                minExtendedWidth: 192,
                scrollable: true,
                backgroundColor: PlateColors.surface,
                indicatorColor: PlateColors.sage,
                leading: const Padding(
                  padding: EdgeInsets.fromLTRB(18, 14, 18, 24),
                  child: SizedBox(width: 156, child: Wordmark()),
                ),
                trailingAtBottom: true,
                trailing: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                  child: Column(
                    children: [
                      if (demo) const IndicatorTag('Demo mode'),
                      TextButton.icon(
                        onPressed: () => context.push('/settings'),
                        icon: const Icon(Icons.account_circle_outlined),
                        label: const Text('Settings'),
                      ),
                    ],
                  ),
                ),
                selectedIndex: selected,
                onDestinationSelected: go,
                destinations: [
                  for (final item in _destinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selected),
                      label: Text(item.label),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
          ],
          Expanded(
            key: const ValueKey('active-screen'),
            child: redirect ? const LoadingState('Opening PlateWise…') : child,
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: PlateColors.line)),
              ),
              child: NavigationBar(
                selectedIndex: selected,
                onDestinationSelected: go,
                destinations: [
                  for (final item in _destinations)
                    NavigationDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selected),
                      label: item.label,
                    ),
                ],
              ),
            ),
    );
  }
}
