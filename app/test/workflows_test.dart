import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/app/app.dart';
import 'package:platewise/core/models.dart';
import 'package:platewise/core/networking/repository.dart';
import 'package:platewise/core/widgets/plate_widgets.dart';
import 'package:platewise/features/meal_logging/review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:timezone/data/latest_all.dart' as timezone;

DemoRepository fresh() {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  return DemoRepository(SharedPreferencesAsync());
}

void main() {
  setUpAll(timezone.initializeTimeZones);
  test('demo text, review, confirmation retry, edit, deletion and hydration persist', () async {
    final repository = fresh();
    await repository.bootstrap();
    await repository.saveProfile(
      const Profile(height: 170, weight: 69, target: 2000),
      targetConfirmed: true,
    );
    final draft = await repository.analyzeText('rice and dal', 'en');
    expect((await repository.overview()).today.meals, isEmpty);
    await repository.saveMeal(draft);
    await repository.saveMeal(draft);
    final stored = (await repository.overview()).today.meals.single;
    expect(stored.range.low, 315);
    final edited = stored.editable.revise([
      stored.draft.items.first.scale(2),
      stored.draft.items.last,
    ]);
    final changed = await repository.saveMeal(edited);
    expect(changed.range.low, 490);
    expect(
      (await repository.overview()).today.representative,
      changed.representative,
    );
    await repository.deleteMeal(draft.id);
    expect((await repository.overview()).today.meals, isEmpty);
    final waterId = ids.v4();
    final water = await repository.saveWater(waterId, 250);
    await repository.saveWater(waterId, 250);
    expect((await repository.overview()).today.waterMl, 250);
    await repository.saveWater(waterId, 450, revision: water.revision);
    expect((await repository.overview()).today.waterMl, 450);
    await repository.removeWater(waterId);
    expect((await repository.overview()).today.waterMl, 0);
    await expectLater(
      repository.saveWater(waterId, 250),
      throwsA(isA<PlateError>()),
    );
    await repository.eraseData(account: false);
    expect((await repository.overview()).profile, isNull);
  });

  testWidgets('loading and failure have accessible status and retry', (
    tester,
  ) async {
    final repo = fresh();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          overviewProvider.overrideWith((ref) async {
            await Future<void>.delayed(const Duration(milliseconds: 400));
            throw const PlateError('Check your connection.');
          }),
        ],
        retry: (_, _) => null,
        child: const PlateWiseApp(),
      ),
    );
    await tester.pump();
    expect(find.byType(LoadingState), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(find.text('Check your connection.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'small phone with large text shows manual fallback without overflow',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = fresh();
      await repo.bootstrap();
      await repo.saveProfile(
        const Profile(height: 170, weight: 69, target: null),
        targetConfirmed: false,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [repositoryProvider.overrideWithValue(repo)],
          child: const PlateWiseApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Log meal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log meal'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enter meal manually'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enter meal manually'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm and log meal'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('onboarding collects measurements and opens an empty log', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 890);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repo = fresh();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repo)],
        child: const PlateWiseApp(),
      ),
    );
    await tester.pumpAndSettle();
    final start = find.text('Set up my profile');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    Finder input(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );
    await tester.enterText(input('Height (cm)'), '170');
    await tester.pump();
    await tester.enterText(input('Weight (kg)'), '69');
    await tester.pump();
    final next = find.text('Continue to Today');
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    final state = await repo.overview();
    expect(state.profile!.height, 170);
    expect(state.profile!.weight, 69);
    expect(state.profile!.target, isNull);
    expect(state.today.meals, isEmpty);
    expect(find.text('Daily calorie estimate'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('food editor scrolls above the keyboard with a long item name', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const name =
        'Long-grain steamed rice with roasted vegetables and homemade masoor dal';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: FoodEstimateEditor(
            initial: FoodItem(
              name: name,
              quantity: 1,
              unit: 'bowl',
              range: CalorieRange(410, 580),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    final apply = find.text('Apply food changes');
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    expect(apply.hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(apply).dy, lessThan(455));
  });
}
