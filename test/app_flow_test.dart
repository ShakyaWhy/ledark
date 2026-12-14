import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledark/app.dart';
import 'package:ledark/core/app_state.dart';
import 'package:ledark/core/catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Catalog catalog;

  setUpAll(() {
    catalog = Catalog.parse(
      File('assets/data/catalog.json').readAsStringSync(),
    );
  });

  Future<AppState> state(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return AppState(await SharedPreferences.getInstance(), catalog);
  }

  Future<void> pumpApp(WidgetTester tester, AppState s) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LeDarkApp(state: s));
    await tester.pumpAndSettle();
  }

  testWidgets('first launch shows the age gate', (tester) async {
    await pumpApp(tester, await state({}));
    expect(find.text('Enter your date of birth'), findsOneWidget);
    expect(find.text('18+'), findsOneWidget);
  });

  testWidgets('onboarding needs a mood before continuing', (tester) async {
    await pumpApp(tester, await state({'ageVerified': true}));
    expect(find.text('Where are you watching from?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('What are you in the mood for?'), findsOneWidget);

    final next = find.widgetWithText(FilledButton, 'Continue');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await tester.tap(find.text('Dark Fantasy'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
  });

  testWidgets(
    'home shows one to watch and one to read, and opens a title page',
    (tester) async {
      await pumpApp(
        tester,
        await state({
          'ageVerified': true,
          'onboarded': true,
          'moods': ['dark_fantasy'],
        }),
      );
      expect(find.text('Tonight.'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Shuffle tonight'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      for (final verb in ['WATCH', 'READ']) {
        expect(find.text(verb), findsWidgets);
      }
      // The poster under WATCH, not one from the rows around it.
      final watch = find.ancestor(
        of: find.text('WATCH'),
        matching: find.byType(Column),
      );
      await tester.tap(
        find.descendant(
          of: watch.first,
          matching: find.bySemanticsLabel(RegExp(r', TV & Movies, ')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('THE VIBE'), findsOneWidget);
      expect(find.text('Add to My List'), findsOneWidget);
    },
  );

  testWidgets('every way in is on the home screen, even in large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      await state({'ageVerified': true, 'onboarded': true}),
    );
    for (final way in [
      'Gem deck',
      'Dark Night for Two',
      'The Descent',
      'Dark Atlas',
      'Banned Somewhere',
      'Your dark DNA',
    ]) {
      await tester.scrollUntilVisible(
        find.text(way),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(way), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Your dark DNA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Your dark DNA'));
    await tester.pumpAndSettle();
    expect(find.text('3 reactions and we can read you.'), findsOneWidget);
  });

  testWidgets('PIN lock covers the app until the right PIN', (tester) async {
    final s = await state({'ageVerified': true, 'onboarded': true});
    await s.setPin('2580');
    s.lock();
    await pumpApp(tester, s);
    expect(find.text('Enter your PIN'), findsOneWidget);
    for (final d in '2580'.split('')) {
      await tester.tap(find.bySemanticsLabel(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsNothing);
    expect(find.text('Tonight.'), findsOneWidget);
  });
}
