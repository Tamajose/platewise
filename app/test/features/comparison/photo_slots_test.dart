import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platewise/features/comparison/presentation/photo_slots.dart';

/// A one-pixel picture, so a slot has something real to draw.
final tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Future<void> show(
  WidgetTester tester, {
  required List<Uint8List?> photos,
  bool canAdd = false,
  void Function(int)? onPick,
  void Function(int)? onRemove,
  VoidCallback? onAdd,
}) async {
  tester.view.physicalSize = const Size(600, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PhotoSlots(
          photos: photos,
          canAdd: canAdd,
          busy: false,
          onPick: onPick ?? (_) {},
          onRemove: onRemove ?? (_) {},
          onAdd: onAdd ?? () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'empty slots invite a photo each, and a dashed one adds a third',
    (tester) async {
      var added = 0;
      final picked = <int>[];
      await show(
        tester,
        photos: [null, null],
        canAdd: true,
        onPick: picked.add,
        onAdd: () => added++,
      );
      expect(find.byTooltip('Add photo 1'), findsOneWidget);
      expect(find.byTooltip('Add photo 2'), findsOneWidget);
      expect(find.text('Add a third option'), findsOneWidget);
      await tester.tap(find.byTooltip('Add photo 2'));
      await tester.tap(find.text('Add a third option'));
      expect(picked, [1]);
      expect(added, 1);
    },
  );

  testWidgets('a full slot can be replaced or removed', (tester) async {
    final removed = <int>[];
    await show(tester, photos: [tinyPng, null], onRemove: removed.add);
    expect(find.byTooltip('Replace photo 1'), findsOneWidget);
    expect(find.byTooltip('Remove option 1'), findsOneWidget);
    // An empty second slot has nothing to remove.
    expect(find.byTooltip('Remove option 2'), findsNothing);
    await tester.tap(find.byTooltip('Remove option 1'));
    expect(removed, [0]);
  });

  testWidgets('no dashed slot once three options are in play', (tester) async {
    await show(tester, photos: [null, null, null]);
    expect(find.text('Add a third option'), findsNothing);
    expect(find.byTooltip('Remove option 3'), findsOneWidget);
  });
}
