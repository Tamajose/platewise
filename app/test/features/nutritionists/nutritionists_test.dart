import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/app/app.dart';
import 'package:platewise/core/domain/domain.dart';
import 'package:platewise/features/nutritionists/data/sample_nutritionists.dart';
import 'package:platewise/features/onboarding/data/onboarding_providers.dart';
import 'package:platewise/features/onboarding/data/onboarding_repositories.dart';
import 'package:platewise/features/today/data/today_providers.dart';
import 'package:platewise/features/today/domain/today_repository.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:timezone/data/latest_all.dart' as timezone;

import '../meal_logging/fakes.dart';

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

  test('every sample listing has all five details', () {
    for (final p in sampleNutritionists) {
      expect(
        [
          p.name,
          p.hospital,
          p.address,
          p.phone,
          p.email,
        ].every((v) => v.isNotEmpty),
        isTrue,
        reason: p.name,
      );
      expect(p.email, endsWith('@example.com'));
    }
  });

  testWidgets('You opens the directory preview with a coming soon banner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rig = Rig(
      overview: const Overview(
        profile: Profile(height: 170, weight: 70, target: 2000),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...rig.overrides,
          todayRepositoryProvider.overrideWithValue(_NoToday()),
          onboardingRepositoryProvider.overrideWithValue(
            const LiveOnboardingRepository(),
          ),
        ],
        child: const PlateWiseApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('You'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find a nutritionist'));
    await tester.pumpAndSettle();

    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.text('Sample listings'), findsOneWidget);
    final first = sampleNutritionists.first;
    expect(find.text(first.name), findsOneWidget);
    expect(find.text(first.hospital), findsOneWidget);
    expect(find.text(first.address), findsOneWidget);
    expect(find.text(first.phone), findsOneWidget);
    expect(find.text(first.email), findsOneWidget);
  });
}
