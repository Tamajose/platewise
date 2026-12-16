import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/core/theme/plate_theme.dart';
import 'package:platewise/core/widgets/widgets.dart';

Widget app(Widget child, {bool reduce = false}) => MaterialApp(
  theme: plateTheme(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('a page wait shows the message once, announced to readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(app(const PageLoading()));
    expect(find.text('Loading your plate…'), findsOneWidget);
    expect(find.bySemanticsLabel('Loading your plate…'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the message can be changed', (tester) async {
    await tester.pumpWidget(
      app(const PageLoading(message: 'Opening PlateWise…')),
    );
    expect(find.text('Opening PlateWise…'), findsOneWidget);
  });

  testWidgets('the loader keeps animating until it is removed', (tester) async {
    await tester.pumpWidget(app(const PageLoading()));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(app(const SizedBox()));
    await tester.pumpAndSettle();
  });

  testWidgets('with reduced motion nothing animates', (tester) async {
    await tester.pumpWidget(app(const PageLoading(), reduce: true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('it fits inside a scroll view and a short screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 260);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const PageLoading()));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(app(ListView(children: const [PageLoading()])));
    expect(tester.takeException(), isNull);
  });
}
