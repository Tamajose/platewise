import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/core/domain/failure.dart';
import 'package:platewise/core/theme/plate_theme.dart';
import 'package:platewise/core/widgets/widgets.dart';
import 'package:platewise/features/sms/data/sms_providers.dart';
import 'package:platewise/features/sms/domain/sms_status.dart';
import 'package:platewise/features/sms/presentation/sms_screen.dart';

class FakeSms implements SmsRepository {
  FakeSms(this.current);
  SmsStatus current;
  final calls = <String>[];
  Failure? failure;

  void _fail() {
    final f = failure;
    if (f != null) throw f;
  }

  @override
  Future<SmsStatus> status() async => current;

  @override
  Future<void> requestCode(String phone) async {
    calls.add('request $phone');
    _fail();
  }

  @override
  Future<SmsStatus> verifyCode(String code) async {
    calls.add('verify $code');
    _fail();
    return current = const SmsStatus(
      available: true,
      canSend: true,
      verified: true,
      phoneHint: '678',
    );
  }

  @override
  Future<SmsStatus> setOptIns({
    bool? dailySummary,
    bool? waterReminder,
    bool? mealLog,
  }) async {
    calls.add(
      mealLog == null
          ? 'opt summary=$dailySummary water=$waterReminder'
          : 'opt meal=$mealLog',
    );
    return current = SmsStatus(
      available: true,
      canSend: current.canSend,
      verified: true,
      phoneHint: current.phoneHint,
      dailySummary: dailySummary ?? current.dailySummary,
      waterReminder: waterReminder ?? current.waterReminder,
      mealLog: mealLog ?? current.mealLog,
    );
  }

  @override
  Future<SmsStatus> removePhone() async {
    calls.add('remove');
    return current = const SmsStatus(
      available: true,
      canSend: true,
      verified: false,
    );
  }
}

const unverified = SmsStatus(available: true, canSend: true, verified: false);
const verified = SmsStatus(
  available: true,
  canSend: true,
  verified: true,
  phoneHint: '678',
);

Future<void> open(WidgetTester tester, FakeSms repository) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [smsRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(theme: plateTheme(), home: const SmsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('where messaging is unavailable the page says so', (
    tester,
  ) async {
    await open(tester, FakeSms(SmsStatus.unavailable));
    expect(
      find.textContaining('not available in this version'),
      findsOneWidget,
    );
    expect(find.text('Send code'), findsNothing);
  });

  testWidgets('a code needs a number and agreement, then verifies the phone', (
    tester,
  ) async {
    final repository = FakeSms(unverified);
    await open(tester, repository);
    PrimaryButton button() => tester.widget(find.byType(PrimaryButton).first);
    expect(button().onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '01712345678');
    await tester.pump();
    expect(button().onPressed, isNull, reason: 'consent is still missing');

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['request 01712345678']);
    expect(find.text('Verification code'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pump();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(repository.calls.last, 'verify 123456');
    expect(find.text('Verified number ending 678'), findsOneWidget);
  });

  testWidgets('a server failure is shown and the form stays', (tester) async {
    final repository = FakeSms(
      unverified,
    )..failure = const Failure('That code is not right.', code: 'CODE_INVALID');
    await open(tester, repository);
    await tester.enterText(find.byType(TextField).first, '01712345678');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.text('That code is not right.'), findsOneWidget);
    expect(find.text('Verification code'), findsNothing);
  });

  testWidgets('the two opt-ins switch separately', (tester) async {
    final repository = FakeSms(verified);
    await open(tester, repository);
    await tester.tap(find.text('Daily calorie summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Water reminder'));
    await tester.pumpAndSettle();
    expect(repository.calls, [
      'opt summary=true water=null',
      'opt summary=null water=true',
    ]);
    expect(repository.current.dailySummary, isTrue);
    expect(repository.current.waterReminder, isTrue);
  });

  testWidgets('logging meals by text has its own switch', (tester) async {
    final repository = FakeSms(verified);
    await open(tester, repository);
    await tester.tap(find.text('Log meals by text'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['opt meal=true']);
    expect(repository.current.mealLog, isTrue);
    expect(repository.current.dailySummary, isFalse);
    expect(repository.current.waterReminder, isFalse);
  });

  testWidgets('messages cannot be switched on where sending is off', (
    tester,
  ) async {
    final repository = FakeSms(
      const SmsStatus(
        available: true,
        canSend: false,
        verified: true,
        phoneHint: '678',
      ),
    );
    await open(tester, repository);
    await tester.tap(find.text('Daily calorie summary'));
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
    expect(find.textContaining('Sending is not set up'), findsOneWidget);
  });

  testWidgets('removing the number asks first', (tester) async {
    final repository = FakeSms(verified);
    await open(tester, repository);
    await tester.tap(find.text('Remove phone number'));
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['remove']);
    expect(find.text('Verify your phone number'), findsOneWidget);
  });
}
