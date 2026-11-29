import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/core/widgets/motion.dart';

Widget app(Widget child, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: child),
  ),
);

double opacityOf(WidgetTester tester) => tester
    .widget<FadeTransition>(find.byType(FadeTransition).last)
    .opacity
    .value;

void main() {
  group('FadeSlideIn', () {
    testWidgets('fades in, and a later item waits for its turn', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const Column(
            children: [
              FadeSlideIn(child: Text('first')),
              FadeSlideIn(index: 3, child: Text('fourth')),
            ],
          ),
        ),
      );
      // The text is already in the tree, so tests and screen readers find it.
      expect(find.text('first'), findsOneWidget);
      expect(find.text('fourth'), findsOneWidget);
      final first = tester
          .widgetList<FadeTransition>(find.byType(FadeTransition))
          .where((f) => f.opacity.value < 1)
          .length;
      expect(first, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      for (final fade in tester.widgetList<FadeTransition>(
        find.byType(FadeTransition),
      )) {
        expect(fade.opacity.value, 1);
      }
    });

    testWidgets('shows at once when the system asks for less animation', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(const FadeSlideIn(index: 5, child: Text('now')), reduce: true),
      );
      expect(opacityOf(tester), 1);
    });
  });

  group('AnimatedCount', () {
    Widget count(int value, {bool reduce = false}) => app(
      AnimatedCount(value: value, builder: (context, shown) => Text('$shown')),
      reduce: reduce,
    );

    testWidgets('appears with its value, then counts to a new one', (
      tester,
    ) async {
      await tester.pumpWidget(count(100));
      expect(find.text('100'), findsOneWidget);
      await tester.pumpWidget(count(200));
      await tester.pump(const Duration(milliseconds: 200));
      final midway = int.parse((tester.widget<Text>(find.byType(Text)).data)!);
      expect(midway, inInclusiveRange(101, 199));
      await tester.pumpAndSettle();
      expect(find.text('200'), findsOneWidget);
    });

    testWidgets('jumps straight to the number under reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(count(100, reduce: true));
      await tester.pumpWidget(count(200, reduce: true));
      await tester.pump();
      expect(find.text('200'), findsOneWidget);
    });
  });

  group('StateSwitcher and whenAnimated', () {
    testWidgets('cross-fades from loading to content', (tester) async {
      Widget show(AsyncValue<String> value) => app(
        value.whenAnimated(
          loading: () => const Text('loading'),
          error: (e, _) => Text('error $e'),
          data: Text.new,
        ),
      );
      await tester.pumpWidget(show(const AsyncLoading()));
      expect(find.text('loading'), findsOneWidget);
      await tester.pumpWidget(show(const AsyncData('hello')));
      // Both are present while the change plays out.
      expect(find.text('loading'), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('loading'), findsNothing);
      expect(find.text('hello'), findsOneWidget);
    });

    testWidgets('keeps one child under reduced motion', (tester) async {
      Widget show(AsyncValue<String> value) => app(
        value.whenAnimated(
          loading: () => const Text('loading'),
          error: (e, _) => Text('error $e'),
          data: Text.new,
        ),
        reduce: true,
      );
      await tester.pumpWidget(show(const AsyncLoading()));
      await tester.pumpWidget(show(const AsyncData('hello')));
      await tester.pump();
      expect(find.text('loading'), findsNothing);
      expect(find.text('hello'), findsOneWidget);
    });
  });
}
