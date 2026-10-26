import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velin/app/velin_app.dart';
import 'package:velin/application/dependencies.dart';
import 'package:velin/domain/scan.dart';

import 'support/fakes.dart';

Future<void> pumpApp(WidgetTester tester, FakeScanner fake) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        scannerDependenciesProvider.overrideWithValue(fake.dependencies),
      ],
      child: const VelinApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'launch requires no permission or image IO; theme and language work',
    (tester) async {
      final fake = FakeScanner();
      await pumpApp(tester, fake);
      expect(find.text('Scan a document'), findsOneWidget);
      expect(fake.opens, 0);
      expect(fake.imports, 0);
      await tester.tap(find.byTooltip('Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Scan a document'))).brightness,
        Brightness.dark,
      );
      await tester.tap(find.byTooltip('Language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Italiano'));
      await tester.pumpAndSettle();
      expect(find.text('Scansiona un documento'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('landing remains usable at 200% text scale', (tester) async {
    final fake = FakeScanner();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, fake);
    expect(find.text('Scan a document'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a restored draft opens the document editor with its tools', (
    tester,
  ) async {
    final fake = FakeScanner()
      ..draft = sampleDocument([
        samplePage('a', needsReview: true),
        samplePage('b'),
      ]);
    await pumpApp(tester, fake);
    expect(find.text('2 pages'), findsOneWidget);
    expect(find.text('Export PDF'), findsOneWidget);
    for (final tool in ['Adjust edges', 'Rotate clockwise', 'Style']) {
      expect(find.byTooltip(tool), findsOneWidget);
    }
    expect(find.text('Edges are correct'), findsOneWidget);
    await tester.tap(find.text('Edges are correct'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('style choices live in one sheet', (tester) async {
    final fake = FakeScanner()
      ..draft = sampleDocument([samplePage('a'), samplePage('b')]);
    await pumpApp(tester, fake);
    await tester.tap(find.byTooltip('Style'));
    await tester.pumpAndSettle();
    expect(find.text('Natural color'), findsOneWidget);
    expect(find.text('Shadow reduction'), findsOneWidget);
    await tester.tap(find.text('Black and white'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply to all pages'));
    await tester.pumpAndSettle();
    expect(
      fake.draft!.pages.every(
        (p) => p.recipe.preset == ScanPreset.blackAndWhite,
      ),
      isTrue,
    );
  });

  testWidgets('export saves, then offers to start a new document', (
    tester,
  ) async {
    final fake = FakeScanner()..draft = sampleDocument([samplePage('a')]);
    await pumpApp(tester, fake);
    await tester.tap(find.text('Export PDF'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Lease');
    await tester.tap(find.text('A4'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(fake.sharer.saved, ['/cache/exports/Lease.pdf']);
    expect(fake.writtenPages!.single.placement.pageWidth, closeTo(595.28, .01));
    expect(find.text('Start a new document?'), findsOneWidget);
    await tester.tap(find.text('New document'));
    await tester.pumpAndSettle();
    expect(find.text('Scan a document'), findsOneWidget);
    expect(fake.draft, isNull);
  });

  testWidgets('discarding asks first', (tester) async {
    final fake = FakeScanner()..draft = sampleDocument([samplePage('a')]);
    await pumpApp(tester, fake);
    await tester.tap(find.byTooltip('Discard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.draft, isNotNull);
    await tester.tap(find.byTooltip('Discard'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(fake.draft, isNull);
    expect(find.text('Scan a document'), findsOneWidget);
  });

  testWidgets('document editor remains usable at 200% text scale', (
    tester,
  ) async {
    final fake = FakeScanner()
      ..draft = sampleDocument([samplePage('a', needsReview: true)]);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, fake);
    expect(find.byTooltip('Style'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
