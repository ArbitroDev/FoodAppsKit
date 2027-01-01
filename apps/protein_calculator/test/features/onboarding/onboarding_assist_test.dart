import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

void main() {
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> typeWeight(WidgetTester tester, String weight) async {
    await tester.enterText(find.byType(TextField), weight);
    await tester.pumpAndSettle();
  }

  testWidgets('works out the goal and saves it', (tester) async {
    final db = openTestDatabase();
    await pumpApp(tester, db);

    await tapVisible(tester, find.text('Work it out'));
    expect(find.text('Enter your weight'), findsOneWidget);

    await typeWeight(tester, '75');
    expect(find.text('90 g'), findsOneWidget);
    expect(find.text('a day, or 1.2 g per kilo'), findsOneWidget);
    expect(
      find.text('Moderate: walking, cycling, 1 to 2 workouts a week'),
      findsOneWidget,
    );

    await tapVisible(tester, find.text('High'));
    await tapVisible(tester, find.text('Lose fat'));
    expect(find.text('135 g'), findsOneWidget);
    expect(find.text('a day, or 1.8 g per kilo'), findsOneWidget);
    expect(find.text('High: 3 to 4 workouts a week'), findsOneWidget);

    await tapVisible(tester, find.text('Get started'));
    expect(await db.settingsDao.getDailyGoal(), 135);
    expect(find.text('Thursday, October 1'), findsOneWidget);
    await disposeApp(tester, db);
  });

  testWidgets('refuses to start without a valid weight', (tester) async {
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));

    await tapVisible(tester, find.text('Get started'));
    expect(find.text('Enter a weight between 30 and 250 kg.'), findsOneWidget);

    await typeWeight(tester, '251');
    expect(find.text('Enter your weight'), findsOneWidget);
    await tapVisible(tester, find.text('Get started'));
    expect(find.text('Enter a weight between 30 and 250 kg.'), findsOneWidget);
    expect(await db.settingsDao.getDailyGoal(), isNull);

    await typeWeight(tester, '75');
    await typeWeight(tester, '');
    expect(find.text('Enter your weight'), findsOneWidget);
    await disposeApp(tester, db);
  });

  testWidgets('caps the goal of a heavy weight', (tester) async {
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));

    await typeWeight(tester, '120');
    await tapVisible(tester, find.text('Very high'));
    await tapVisible(tester, find.text('Lose fat'));

    expect(find.text('200 g'), findsOneWidget);
    expect(
      find.text('a day, the highest value offered (1.7 g per kilo)'),
      findsOneWidget,
    );
    await disposeApp(tester, db);
  });

  testWidgets('reminds that muscle needs training at a low activity', (
    tester,
  ) async {
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));
    await typeWeight(tester, '70');
    const reminder =
        'To build muscle, protein is not enough: strength training is needed '
        'too.';

    await tapVisible(tester, find.text('Build muscle'));
    expect(find.text(reminder), findsNothing);
    await tapVisible(tester, find.text('Low'));
    expect(find.text(reminder), findsOneWidget);
    await tapVisible(tester, find.text('Moderate'));
    expect(find.text(reminder), findsNothing);
    await disposeApp(tester, db);
  });

  testWidgets('keeps the goal worked out to adjust it', (tester) async {
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));
    await typeWeight(tester, '75');
    await tapVisible(tester, find.text('High'));

    await tapVisible(tester, find.text('Enter it'));
    expect(find.text('Your daily\ngoal'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '105',
    );

    await tapVisible(tester, find.text('Work it out'));
    expect(find.text('105 g'), findsOneWidget);
    await disposeApp(tester, db);
  });

  /// A 360 x 640 dp phone.
  void useSmallPhone(WidgetTester tester, {double textScale = 1}) {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  double scrollOffset(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  testWidgets('scrolls the page on a drag over the labels', (tester) async {
    useSmallPhone(tester);
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));
    await typeWeight(tester, '75');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final before = scrollOffset(tester);
    await tester.drag(find.text('Lose fat'), const Offset(0, -150));
    await tester.pumpAndSettle();

    expect(scrollOffset(tester), greaterThan(before));
    expect(find.text('a day, or 1.2 g per kilo'), findsOneWidget);
    await disposeApp(tester, db);
  });

  testWidgets('brings the weight error on screen', (tester) async {
    useSmallPhone(tester);
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text('Get started'));

    final error = find.text('Enter a weight between 30 and 250 kg.');
    expect(error, findsOneWidget);
    final top = tester.getTopLeft(error).dy;
    expect(top, greaterThanOrEqualTo(0));
    expect(top, lessThan(640));
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
    await disposeApp(tester, db);
  });

  testWidgets('shows a weight out of range while typing', (tester) async {
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));

    await typeWeight(tester, '260');
    expect(find.text('Enter a weight between 30 and 250 kg.'), findsOneWidget);

    // "20" may still become "200": its error waits for the field to be left.
    await typeWeight(tester, '20');
    expect(find.text('Enter a weight between 30 and 250 kg.'), findsNothing);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('Enter a weight between 30 and 250 kg.'), findsOneWidget);
    await disposeApp(tester, db);
  });

  testWidgets('names the weight field for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));

    expect(
      tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
      contains('Your weight'),
    );
    expect(find.bySemanticsLabel(RegExp(r'^Your activity$')), findsOneWidget);
    await disposeApp(tester, db);
    handle.dispose();
  });

  testWidgets('shows the grams per kilo with a decimal comma in French', (
    tester,
  ) async {
    final db = openTestDatabase();
    await pumpApp(tester, db, locales: const [Locale('fr', 'FR')]);
    await tapVisible(tester, find.text('Calcul assisté'));

    await typeWeight(tester, '75');

    expect(find.text('90 g'), findsOneWidget);
    expect(find.text('par jour, soit 1,2 g par kilo'), findsOneWidget);
    expect(
      find.text('Modérée : marche, vélo, 1 à 2 séances par semaine'),
      findsOneWidget,
    );
    await disposeApp(tester, db);
  });

  testWidgets('keeps the whole weight visible with a very large text', (
    tester,
  ) async {
    useSmallPhone(tester, textScale: 2);
    final db = openTestDatabase();
    await pumpApp(tester, db);
    await tapVisible(tester, find.text('Work it out'));

    await typeWeight(tester, '250');

    // The field would scroll its text if it were too narrow for it.
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    expect(editable.renderEditable.offset.pixels, 0);
    expect(
      tester.getRect(find.byType(TextField)).right,
      lessThanOrEqualTo(360),
    );
    expect(tester.takeException(), isNull);
    await disposeApp(tester, db);
  });

  testWidgets('fits a small phone with a large text', (tester) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final db = openTestDatabase();
    await pumpApp(tester, db);

    await tapVisible(tester, find.text('Work it out'));
    await typeWeight(tester, '75');
    await tapVisible(tester, find.text('Lose fat and build muscle'));

    expect(tester.takeException(), isNull);
    expect(find.text('115 g'), findsOneWidget);
    await disposeApp(tester, db);
  });
}
