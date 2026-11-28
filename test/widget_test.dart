import 'dart:io';

import 'package:cgpa_predictor_bd/app/app.dart';
import 'package:cgpa_predictor_bd/app/edition.dart';
import 'package:cgpa_predictor_bd/app/theme.dart';
import 'package:cgpa_predictor_bd/data/models.dart';
import 'package:cgpa_predictor_bd/data/storage.dart';
import 'package:cgpa_predictor_bd/features/settings/settings_screen.dart';
import 'package:cgpa_predictor_bd/state/providers.dart';
import 'package:cgpa_predictor_bd/widgets/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => useGoogleFonts = false);

  final catalog = Catalog.parse(File('assets/grading.json').readAsStringSync());

  Future<MemoryStorage> pumpApp(
    WidgetTester tester, {
    MemoryStorage? storage,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final s = storage ?? MemoryStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(s),
          catalogProvider.overrideWithValue(catalog),
        ],
        child: const CgpaApp(),
      ),
    );
    await tester.pumpAndSettle();
    return s;
  }

  testWidgets('opens on UIU with its orange theme', (tester) async {
    await pumpApp(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('university-pill')),
        matching: find.text('UIU'),
      ),
      findsWidgets,
    );
    expect(find.text('Predicted CGPA'), findsOneWidget);
    final ctx = tester.element(find.text('Predicted CGPA'));
    // Fidelity scheme keeps the container close to the brand orange.
    final container = Theme.of(ctx).colorScheme.primaryContainer;
    expect((container.r * 255) > (container.b * 255), isTrue);
  });

  testWidgets('entering standing and a grade updates the prediction', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.enterText(find.widgetWithText(TextField, 'e.g. 60'), '60');
    await tester.enterText(find.widgetWithText(TextField, 'e.g. 3.45'), '3.00');
    await tester.pumpAndSettle();
    // Default course: 3 cr with the top grade (A = 4.00) -> (180 + 12) / 63 = 3.05
    expect(find.text('3.05'), findsOneWidget);
    await tester.tap(find.text('B').first);
    await tester.pumpAndSettle();
    // (180 + 9) / 63 = 3.00
    expect(find.text('3.00'), findsWidgets);
  });

  testWidgets('dark mode toggle is saved', (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();
    expect(s.values['themeMode'], 'dark');
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);
  });

  testWidgets('switching university changes the grade options', (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('university-pill')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search universities'),
      'BRAC',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('BRAC University'));
    await tester.pumpAndSettle();
    expect(s.values['universityId'], 'bracu');
    expect(
      find.descendant(
        of: find.byKey(const Key('university-pill')),
        matching: find.text('BRACU'),
      ),
      findsOneWidget,
    );
    expect(find.text('A+'), findsWidgets); // BRACU starts at A+, UIU at A
  });

  testWidgets('a custom university is saved to the phone', (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('university-pill')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add custom university'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Green University of Bangladesh'),
      'Test University',
    );
    await tester.enterText(find.widgetWithText(TextField, 'e.g. GUB'), 'TU');
    await tester.scrollUntilVisible(
      find.text('Save to this phone'),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('editor-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Save to this phone'));
    await tester.pumpAndSettle();
    expect(s.custom.length, 1);
    expect(s.values['universityId'], startsWith('custom_'));
    expect(
      find.descendant(
        of: find.byKey(const Key('university-pill')),
        matching: find.text('TU'),
      ),
      findsWidgets,
    );
  });

  testWidgets('editor shows plain errors instead of saving bad data', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('university-pill')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add custom university'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Save to this phone'),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('editor-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Save to this phone'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining("Add the university's full name."),
      findsOneWidget,
    );
    expect(s.custom, isEmpty);
  });

  testWidgets('finish semester moves the term into standing and history', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await tester.enterText(find.widgetWithText(TextField, 'e.g. 60'), '60');
    await tester.enterText(find.widgetWithText(TextField, 'e.g. 3.45'), '3.00');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Finish semester'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Finish semester'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Semester saved'), findsOneWidget);
    expect(s.values['session'], contains('history'));
    // The standing fields now show the new totals.
    expect(find.widgetWithText(TextField, '63'), findsOneWidget);
    expect(find.widgetWithText(TextField, '3.05'), findsOneWidget);
    // Undo puts the old standing back.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '60'), findsOneWidget);
  });

  testWidgets('switching tabs fades but keeps what was typed', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Target'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '30'), '45');
    await tester.tap(find.text('Predict'));
    await tester.pump(); // starts the transition
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-transition the new tab is partly faded in.
    final fades = tester.widgetList<FadeTransition>(
      find.byType(FadeTransition),
    );
    expect(
      fades.any((f) => f.opacity.value > 0 && f.opacity.value < 1),
      isTrue,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Target'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '45'), findsOneWidget);
  });

  testWidgets('Remove animations: new course appears at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester);
    await tester.scrollUntilVisible(
      find.text('Add course'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add course'));
    await tester.pump(); // a single frame, no settling
    expect(find.text('Course 2'), findsOneWidget);
    final size = tester.widget<SizeTransition>(
      find
          .ancestor(
            of: find.text('Course 2'),
            matching: find.byType(SizeTransition),
          )
          .first,
    );
    expect(size.sizeFactor.value, 1);
  });

  testWidgets('removed course can be undone', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Remove course'));
    await tester.pumpAndSettle();
    expect(find.text('Course 1'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Course 1'), findsOneWidget);
  });

  testWidgets('selected tab icon stands out on every university color', (
    tester,
  ) async {
    await pumpApp(tester);
    for (final u in catalog.universities) {
      for (final b in Brightness.values) {
        final cs = buildTheme(u.color, b).colorScheme;
        final theme = buildTheme(u.color, b).navigationBarTheme;
        final icon = theme.iconTheme!.resolve({WidgetState.selected})!.color!;
        final ratio = _contrast(icon, cs.primaryContainer);
        expect(ratio, greaterThanOrEqualTo(3.0), reason: '${u.id} $b: $ratio');
      }
    }
  });
  testWidgets('settings shows the app logo', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(AppLogo),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text(kAppName), findsOneWidget);
    expect(find.textContaining(kEditionLabel), findsOneWidget);
  });
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
