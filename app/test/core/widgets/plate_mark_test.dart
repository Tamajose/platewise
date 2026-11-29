import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/core/widgets/widgets.dart';

void main() {
  testWidgets('the mark is drawn in the size it is given', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: PlateMark(size: 48))),
    );
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(PlateMark),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(paint.size, const Size.square(48));
    expect(paint.painter, isA<PlateMarkPainter>());
  });

  test('it repaints only when its colours change', () {
    const light = PlateMarkPainter();
    expect(light.shouldRepaint(const PlateMarkPainter()), isFalse);
    expect(light.shouldRepaint(const PlateMarkPainter(onDark: true)), isTrue);
  });

  testWidgets('it paints without errors in both colours', (tester) async {
    for (final onDark in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: ColoredBox(
            color: const Color(0xFF1B5F48),
            child: Center(child: PlateMark(size: 120, onDark: onDark)),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the wordmark shows the mark beside the name', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Wordmark())),
    );
    expect(find.byType(PlateMark), findsOneWidget);
    expect(find.text('PlateWise'), findsOneWidget);
  });
}
