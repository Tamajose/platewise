import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/app/app.dart';
import 'package:platewise/core/domain/domain.dart';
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

  testWidgets('Profile and goals shows details until Edit is tapped', (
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
    await tester.tap(find.text('Profile and goals'));
    await tester.pumpAndSettle();

    // Read only: the values show, with no inputs and no save button.
    expect(find.text('2,000 kcal'), findsOneWidget);
    expect(find.text('170 cm'), findsOneWidget);
    expect(find.text('70.0 kg'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Save profile'), findsNothing);

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsWidgets);
    expect(find.text('Save profile'), findsOneWidget);

    // Cancel goes back to the details without saving.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('2,000 kcal'), findsOneWidget);
  });
}
