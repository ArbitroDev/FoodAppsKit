import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/notched_slider.dart';

void main() {
  const labels = ['Low', 'Moderate', 'High', 'Very high'];

  Future<List<int>> pumpSlider(
    WidgetTester tester, {
    int selected = 1,
    bool labelsOnLeft = true,
  }) async {
    final picked = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 160,
              height: 240,
              child: StatefulBuilder(
                builder: (context, setState) => NotchedSlider(
                  labels: labels,
                  selected: selected,
                  semanticLabel: 'Your activity',
                  filled: true,
                  labelsOnLeft: labelsOnLeft,
                  onChanged: (index) {
                    picked.add(index);
                    setState(() => selected = index);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return picked;
  }

  testWidgets('picks the notch of a touched label', (tester) async {
    final picked = await pumpSlider(tester);

    await tester.tap(find.text('Very high'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();

    expect(picked, [3, 0]);
  });

  testWidgets('picks a label on the right too', (tester) async {
    final picked = await pumpSlider(tester, labelsOnLeft: false);

    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();

    expect(picked, [2]);
  });

  testWidgets('follows a drag along the track', (tester) async {
    final picked = await pumpSlider(tester, selected: 0);
    final slider = tester.getRect(find.byType(NotchedSlider));
    // The track is on the right of the labels, at the bottom notch.
    final start = Offset(
      slider.right - NotchedSlider.trackWidth / 2,
      slider.bottom - slider.height / 8,
    );

    await tester.dragFrom(start, Offset(0, -slider.height * 3 / 4));
    await tester.pumpAndSettle();

    expect(picked.last, 3);
  });

  testWidgets('leaves a drag over the labels to the page', (tester) async {
    final picked = await pumpSlider(tester, selected: 0);

    await tester.drag(find.text('Moderate'), const Offset(0, -120));
    await tester.pumpAndSettle();

    expect(picked, isEmpty);
  });

  testWidgets('is a slider for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    final picked = await pumpSlider(tester);

    final node = tester.getSemantics(find.byType(NotchedSlider));
    expect(
      node,
      matchesSemantics(
        isSlider: true,
        label: 'Your activity',
        value: 'Moderate',
        increasedValue: 'High',
        decreasedValue: 'Low',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );

    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(picked, [2]);
    handle.dispose();
  });

  testWidgets('goes down with the decrease action', (tester) async {
    final handle = tester.ensureSemantics();
    final picked = await pumpSlider(tester);

    final node = tester.getSemantics(find.byType(NotchedSlider));
    node.owner!.performAction(node.id, SemanticsAction.decrease);
    await tester.pumpAndSettle();

    expect(picked, [0]);
    handle.dispose();
  });

  testWidgets('cannot go below the first notch', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSlider(tester, selected: 0);

    expect(
      tester.getSemantics(find.byType(NotchedSlider)),
      matchesSemantics(
        isSlider: true,
        label: 'Your activity',
        value: 'Low',
        increasedValue: 'Moderate',
        hasIncreaseAction: true,
      ),
    );
    handle.dispose();
  });
}
