import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/app/app.dart';
import 'package:platewise/core/data/core_providers.dart';
import 'package:platewise/core/domain/domain.dart';
import 'package:platewise/features/onboarding/data/onboarding_providers.dart';
import 'package:platewise/features/onboarding/data/onboarding_repositories.dart';
import 'package:platewise/features/today/data/today_providers.dart';
import 'package:platewise/features/today/domain/today_repository.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:timezone/data/latest_all.dart' as timezone;

import '../features/meal_logging/fakes.dart';

final day = DateTime.utc(2026, 6, 1);

SavedMeal meal(String id) => SavedMeal(
  MealDraft(id: id, source: MealSource.text, items: const [rice]),
  DateTime.utc(2026, 6, 1, 6),
  'rev',
  200,
);

Overview overview({List<SavedMeal> meals = const []}) => Overview(
  profile: const Profile(height: 170, weight: 70, target: 2000),
  meals: meals,
  targets: const [TargetSnapshot('2026-01-01', 2000)],
  localDay: day,
);

class _NoToday implements TodayRepository {
  @override
  Future<void> deleteMeal(String id) async {}
}

void main() {
  setUpAll(timezone.initializeTimeZones);
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<(Rig, StreamController<void>)> open(
    WidgetTester tester, {
    required bool remote,
  }) async {
    tester.view.physicalSize = const Size(700, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rig = Rig(overview: overview());
    final changes = StreamController<void>.broadcast();
    addTearDown(changes.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...rig.overrides,
          remoteDataProvider.overrideWithValue(remote),
          dataChangesProvider.overrideWith((ref) => changes.stream),
          todayRepositoryProvider.overrideWithValue(_NoToday()),
          onboardingRepositoryProvider.overrideWithValue(
            const LiveOnboardingRepository(),
          ),
        ],
        child: const PlateWiseApp(),
      ),
    );
    await tester.pumpAndSettle();
    return (rig, changes);
  }

  group('live refresh', () {
    testWidgets('a meal saved elsewhere shows up without any action', (
      tester,
    ) async {
      final (rig, changes) = await open(tester, remote: true);
      expect(find.text('No meals logged yet'), findsOneWidget);

      // A text message saves a meal: the database announces it.
      rig.overviews.value = overview(meals: [meal('sms')]);
      changes.add(null);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('No meals logged yet'), findsNothing);
      expect(find.text('Steamed rice'), findsOneWidget);
    });

    testWidgets('a burst of changes causes one fetch', (tester) async {
      final (rig, changes) = await open(tester, remote: true);
      final before = rig.overviews.reads;
      for (var i = 0; i < 4; i++) {
        changes.add(null);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(rig.overviews.reads, before + 1);
    });

    testWidgets('it checks again every 45 seconds as a safety net', (
      tester,
    ) async {
      final (rig, _) = await open(tester, remote: true);
      final before = rig.overviews.reads;
      await tester.pump(const Duration(seconds: 46));
      await tester.pumpAndSettle();
      expect(rig.overviews.reads, before + 1);
    });

    testWidgets('local demo data is never fetched again by itself', (
      tester,
    ) async {
      final (rig, changes) = await open(tester, remote: false);
      final before = rig.overviews.reads;
      changes.add(null);
      await tester.pump(const Duration(seconds: 50));
      await tester.pumpAndSettle();
      expect(rig.overviews.reads, before);
    });

    testWidgets('returning to the app fetches the latest', (tester) async {
      final (rig, _) = await open(tester, remote: true);
      final before = rig.overviews.reads;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      // The midnight check also fires here, since the fixture's day is old.
      expect(rig.overviews.reads, greaterThan(before));
    });
  });
}
