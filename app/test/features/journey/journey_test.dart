import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/app/app.dart';
import 'package:platewise/core/data/demo/demo_store.dart';
import 'package:platewise/core/domain/domain.dart';
import 'package:platewise/core/widgets/widgets.dart';
import 'package:platewise/features/journey/data/journey_mapper.dart';
import 'package:platewise/features/journey/data/journey_providers.dart';
import 'package:platewise/features/journey/data/journey_repositories.dart';
import 'package:platewise/features/journey/domain/journey.dart';
import 'package:platewise/features/onboarding/data/onboarding_providers.dart';
import 'package:platewise/features/onboarding/data/onboarding_repositories.dart';
import 'package:platewise/features/today/data/today_providers.dart';
import 'package:platewise/features/today/domain/today_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:timezone/data/latest_all.dart' as timezone;

import '../meal_logging/fakes.dart';

ActivityEntry steps(String id, DateTime at, int calories) => ActivityEntry(
  id: id,
  at: at,
  kind: ActivityKind.steps,
  steps: 8000,
  calories: calories,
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

  group('numbers', () {
    test('steps become an estimated burn from body weight', () {
      expect(estimateStepCalories(8000, 70), 280);
      expect(estimateStepCalories(1, 30), 1);
    });

    test('typed numbers are checked, including Bangla digits', () {
      expect(parseWhole('8,000'.replaceAll(',', ''), max: maxSteps), 8000);
      expect(parseWhole('৮০০০', max: maxSteps), 8000);
      expect(parseWhole('0', max: maxSteps), isNull);
      expect(parseWhole('100001', max: maxSteps), isNull);
      expect(parseWhole('abc', max: maxSteps), isNull);
    });

    test('weights convert from pounds and stay in range', () {
      expect(parseWeightKg('72.46', us: false), 72.5);
      expect(parseWeightKg('72,4', us: false), 72.4);
      expect(parseWeightKg('154', us: true), 69.9);
      expect(parseWeightKg('29', us: false), isNull);
      expect(parseWeightKg('351', us: false), isNull);
    });
  });

  group('journey', () {
    test('burn adds up by the person\'s own calendar day', () {
      // 18:30 UTC is 00:30 the next day in Dhaka.
      final late = DateTime.utc(2026, 6, 1, 18, 30);
      final journey = Journey(
        activities: [
          steps('a', DateTime.utc(2026, 6, 1, 3), 200),
          steps('b', late, 100),
          steps('c', DateTime.utc(2026, 6, 1, 9), 50),
        ],
      );
      expect(journey.burnedOn(DateTime.utc(2026, 6, 1), 'Asia/Dhaka'), 250);
      expect(journey.burnedOn(DateTime.utc(2026, 6, 2), 'Asia/Dhaka'), 100);
    });

    test('it survives the round trip through the API shape', () {
      final journey = Journey(
        goal: const JourneyGoal(weightKg: 65.5, dailyBurn: 400),
        activities: [
          ActivityEntry(
            id: 'w',
            at: DateTime.utc(2026, 6, 1, 3),
            kind: ActivityKind.workout,
            minutes: 30,
            calories: 250,
            label: 'Run',
          ),
        ],
        weights: [WeightEntry('x', DateTime.utc(2026, 6, 1), 70.2)],
      );
      final back = journeyFromJson(journeyToJson(journey));
      expect(back.goal.weightKg, 65.5);
      expect(back.goal.dailyBurn, 400);
      expect(back.activities.single.label, 'Run');
      expect(back.activities.single.kind, ActivityKind.workout);
      expect(back.weights.single.kg, 70.2);
      expect(journeyFromJson({'goal': null}).goal.isEmpty, isTrue);
    });
  });

  group('demo repository', () {
    test(
      'saving twice keeps one entry, removing removes it, and it persists',
      () async {
        final prefs = SharedPreferencesAsync();
        final repo = DemoJourneyRepository(prefs);
        final entry = steps('a', DateTime.utc(2026, 6, 1), 200);
        await repo.saveActivity(entry);
        await repo.saveActivity(entry);
        await repo.saveWeight(WeightEntry('w', DateTime.utc(2026, 6, 1), 70));
        await repo.saveGoal(const JourneyGoal(dailyBurn: 300));
        expect((await repo.load()).activities, hasLength(1));

        final again = await DemoJourneyRepository(prefs).load();
        expect(again.activities.single.calories, 200);
        expect(again.weights.single.kg, 70);
        expect(again.goal.dailyBurn, 300);

        await repo.removeActivity('a');
        await repo.removeWeight('w');
        final empty = await repo.load();
        expect(empty.activities, isEmpty);
        expect(empty.weights, isEmpty);
      },
    );
  });

  test(
    'the demo overview carries the burn log and weights, without saving them',
    () async {
      final prefs = SharedPreferencesAsync();
      final repo = DemoJourneyRepository(prefs);
      await repo.saveActivity(steps('a', DateTime.utc(2026, 6, 1), 200));
      await repo.saveWeight(WeightEntry('w', DateTime.utc(2026, 6, 1), 70));
      final store = DemoStore(
        prefs,
        extras: () async {
          final data = await repo.load();
          return (activities: data.activities, weights: data.weights);
        },
      );
      final overview = await store.read();
      expect(overview.activities.single.calories, 200);
      expect(overview.weights.single.kg, 70);
      // The store itself keeps neither, so the journey stays the only owner.
      expect((await DemoStore(prefs).read()).activities, isEmpty);
    },
  );

  group('screen', () {
    Future<DemoJourneyRepository> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(700, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final today = dayAt(localTime(DateTime.now().toUtc(), 'Asia/Dhaka'));
      final repo = DemoJourneyRepository(SharedPreferencesAsync());
      final rig = Rig(
        overview: Overview(
          profile: const Profile(height: 170, weight: 70, target: 2000),
          targets: const [TargetSnapshot('2026-01-01', 2000)],
          localDay: today,
        ),
      );
      // The real app adds the burn log to the overview; so does this fake.
      final base = rig.overviews.value;
      rig.overviews.source = () async =>
          base.copyWith(activities: (await repo.load()).activities);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...rig.overrides,
            journeyRepositoryProvider.overrideWithValue(repo),
            todayRepositoryProvider.overrideWithValue(_NoToday()),
            onboardingRepositoryProvider.overrideWithValue(
              const LiveOnboardingRepository(),
            ),
          ],
          child: const PlateWiseApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meals today'), findsOneWidget);
      await tester.tap(find.text('Burned'));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('Today switches to Burned and it starts empty', (tester) async {
      await open(tester);
      expect(find.text('Meals today'), findsNothing);
      expect(find.text('Burned today'), findsOneWidget);
      expect(find.text('No weight logged yet'), findsOneWidget);
      expect(find.text('Nothing logged in the last seven days.'), findsOne);
    });

    testWidgets('logging steps adds an estimated burn that can be changed', (
      tester,
    ) async {
      final repo = await open(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Log activity'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Steps walked'),
        '8000',
      );
      await tester.pump();
      // 8,000 steps at the profile's 70 kg.
      expect(find.text('280'), findsOneWidget);
      await tester.tap(find.text('Save activity'));
      await tester.pumpAndSettle();

      final journey = await repo.load();
      expect(journey.activities.single.steps, 8000);
      expect(journey.activities.single.calories, 280);
      expect(find.text('8,000 steps'), findsOneWidget);
      expect(find.text('280'), findsWidgets);
      expect(find.text('Nothing logged in the last seven days.'), findsNothing);
    });

    testWidgets('Intake links to today\'s burn once there is some', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Log activity'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Steps walked'),
        '8000',
      );
      await tester.tap(find.text('Save activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Intake'));
      await tester.pumpAndSettle();
      expect(find.text('Burned today'), findsOneWidget);
      expect(find.text('280 kcal'), findsOneWidget);
      await tester.tap(find.text('Burned today'));
      await tester.pumpAndSettle();
      expect(find.text('Last 7 days'), findsOneWidget);
    });

    testWidgets('a workout needs minutes and calories', (tester) async {
      final repo = await open(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Log activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save activity'));
      await tester.pumpAndSettle();
      expect(find.text('Enter 1–1,440 minutes.'), findsOneWidget);
      expect(find.text('Enter 1–10,000 kcal.'), findsOneWidget);
      expect((await repo.load()).activities, isEmpty);
    });

    testWidgets('weight and goals are saved, and an entry can be removed', (
      tester,
    ) async {
      final repo = await open(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Log weight'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '72.4');
      await tester.tap(find.text('Save weight'));
      await tester.pumpAndSettle();
      expect((await repo.load()).weights.single.kg, 72.4);
      expect(find.text('No weight logged yet'), findsNothing);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Set goals'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Daily burn goal (kcal)'),
        '400',
      );
      await tester.tap(find.text('Save goals'));
      await tester.pumpAndSettle();
      expect((await repo.load()).goal.dailyBurn, 400);
      expect(
        find.descendant(
          of: find.widgetWithText(Surface, 'Your goals'),
          matching: find.text('400'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Weight entry actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove entry'));
      await tester.pumpAndSettle();
      expect((await repo.load()).weights, isEmpty);
    });
  });
}
