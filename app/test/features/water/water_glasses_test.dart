import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/features/water/presentation/water_glasses.dart';

Future<void> show(WidgetTester tester, int amount, int goal) => tester
    .pumpWidget(MaterialApp(home: Scaffold(body: WaterGlasses(amount, goal))));

Finder segments([String kind = '']) => find.byWidgetPredicate((w) {
  final key = w.key;
  return key is ValueKey<String> && key.value.startsWith('glass-$kind');
});

void main() {
  testWidgets('a 2,000 ml goal is eight glasses of 250 ml', (tester) async {
    await show(tester, 1250, 2000);
    expect(segments(), findsNWidgets(8));
    expect(find.text('5 of 8 glasses'), findsOneWidget);
    expect(segments('full'), findsNWidgets(5));
  });

  testWidgets('more than half a glass shows a part-filled segment', (
    tester,
  ) async {
    await show(tester, 400, 2000);
    expect(find.text('1 of 8 glasses'), findsOneWidget);
    expect(segments('full'), findsNWidgets(1));
    expect(segments('half'), findsNWidgets(1));
  });

  testWidgets('the number of glasses stays between four and twelve', (
    tester,
  ) async {
    await show(tester, 0, 500);
    expect(segments(), findsNWidgets(4));
    await show(tester, 0, 5000);
    expect(segments(), findsNWidgets(12));
  });

  testWidgets('it reads out the amounts for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await show(tester, 500, 2000);
    expect(
      find.bySemanticsLabel('500 of 2000 milliliters logged'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
