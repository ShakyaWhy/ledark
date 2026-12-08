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

  testWidgets('home shows four picks and opens a title page', (tester) async {
    await pumpApp(
      tester,
      await state({
        'ageVerified': true,
        'onboarded': true,
        'moods': ['dark_fantasy'],
      }),
    );
    expect(find.text('Tonight.'), findsOneWidget);
    for (final verb in ['WATCH', 'READ', 'PLAY']) {
      expect(find.text(verb), findsWidgets);
    }
    await tester.tap(find.bySemanticsLabel(RegExp(r', TV & Movies, ')).first);
    await tester.pumpAndSettle();
    expect(find.text('THE VIBE'), findsOneWidget);
    expect(find.text('Add to My List'), findsOneWidget);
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
