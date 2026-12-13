import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/app/branch_stack.dart';

class _Counter extends StatefulWidget {
  const _Counter(this.label);
  final String label;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => taps++),
    child: Text('${widget.label}:$taps'),
  );
}

Widget _host(int index) => MaterialApp(
  home: BranchStack(
    currentIndex: index,
    children: const [_Counter('a'), _Counter('b')],
  ),
);

void main() {
  testWidgets('switching eases between screens and keeps their state', (
    tester,
  ) async {
    await tester.pumpWidget(_host(0));
    await tester.tap(find.text('a:0'));
    await tester.pump();
    expect(find.text('a:1'), findsOneWidget);

    await tester.pumpWidget(_host(1));
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-way both are on screen: one leaving, one arriving.
    expect(find.text('a:1'), findsOneWidget);
    expect(find.text('b:0'), findsOneWidget);

    await tester.pumpAndSettle();
    // Settled: the old screen is out of the tree's visible part.
    expect(find.text('a:1', skipOffstage: true), findsNothing);
    expect(find.text('b:0'), findsOneWidget);

    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();
    // Coming back finds the screen as it was left.
    expect(find.text('a:1'), findsOneWidget);
  });

  testWidgets('with animations turned off the switch is immediate', (
    tester,
  ) async {
    Widget host(int index) => MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: _host(index),
    );
    await tester.pumpWidget(host(0));
    await tester.pumpWidget(host(1));
    await tester.pump();
    expect(find.text('a:0'), findsNothing);
    expect(find.text('b:0'), findsOneWidget);
  });
}
