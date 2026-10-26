import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:velin/domain/scan.dart';

ScanPage page(String id) => ScanPage(
  id: id,
  sourceId: 'source-$id',
  sourcePath: '$id.jpg',
  width: 200,
  height: 300,
  recipe: PageRecipe(),
);

void main() {
  test('rejects crossed, reversed, degenerate and non-finite corners', () {
    final invalid = [
      const [Point2(0, 0), Point2(1, 1), Point2(1, 0), Point2(0, 1)],
      const [Point2(0, 0), Point2(0, 1), Point2(1, 1), Point2(1, 0)],
      const [
        Point2(0, 0),
        Point2(.001, 0),
        Point2(.001, .001),
        Point2(0, .001),
      ],
      const [Point2(double.nan, 0), Point2(1, 0), Point2(1, 1), Point2(0, 1)],
      const [Point2(-.1, 0), Point2(1, 0), Point2(1, 1), Point2(0, 1)],
    ];
    for (final corners in invalid) {
      expect(() => DocumentQuad(corners), throwsArgumentError);
    }
  });
  test(
    'quad owns corners and rejects invalid drag without changing current quad',
    () {
      final input = [
        const Point2(0, 0),
        const Point2(1, 0),
        const Point2(1, 1),
        const Point2(0, 1),
      ];
      final quad = DocumentQuad(input);
      input[0] = const Point2(.1, .1);
      expect(quad.corners[0], const Point2(0, 0));
      expect(quad.replacing(0, const Point2(1, 1)), isNull);
      expect(
        quad.replacing(0, const Point2(-1, -1))!.corners[0],
        const Point2(0, 0),
      );
      expect(() => quad.corners.clear(), throwsUnsupportedError);
    },
  );
  test('recipe roundtrip preserves exact parameters and engine version', () {
    final recipe = PageRecipe(
      quad: DocumentQuad(const [
        Point2(.1, .1),
        Point2(.9, .2),
        Point2(.8, .9),
        Point2(.1, .8),
      ]),
      quarterTurns: 3,
      preset: ScanPreset.blackAndWhite,
      shadowStrength: .35,
    );
    final restored = PageRecipe.fromJson(
      jsonDecode(jsonEncode(recipe.toJson())) as Map<String, dynamic>,
    );
    expect(restored.toJson(), recipe.toJson());
    expect(() => PageRecipe(version: 999), throwsArgumentError);
    expect(() => PageRecipe(shadowStrength: double.nan), throwsArgumentError);
    expect(() => PageRecipe(quarterTurns: -1), throwsArgumentError);
  });
  test('stale render cannot publish over a newer edit', () {
    final original = page('a');
    final edited = original.edited(original.recipe.copyWith(quarterTurns: 1));
    expect(edited.revision, 1);
    expect(identical(edited.withPreview('stale.jpg', 0), edited), isTrue);
    expect(edited.withPreview('current.jpg', 1).previewPath, 'current.jpg');
    expect(original.recipe.quarterTurns, 0);
    expect(edited.sourcePath, original.sourcePath);
  });
  test(
    'reorders transaction-ready snapshots using Flutter insertion semantics',
    () {
      final document = ScanDocument(
        id: 'd',
        title: 'Scan',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        pages: [page('a'), page('b'), page('c')],
      );
      expect(document.reorder(0, 3).pages.map((p) => p.id), ['b', 'c', 'a']);
      expect(document.reorder(2, 0).pages.map((p) => p.id), ['c', 'a', 'b']);
      expect(document.pages.map((p) => p.id), ['a', 'b', 'c']);
      expect(
        () => document.copyWith(pages: List.generate(101, (i) => page('$i'))),
        throwsArgumentError,
      );
      expect(
        () => document.copyWith(pages: [page('a'), page('a')]),
        throwsArgumentError,
      );
    },
  );
  test(
    'allocation bounds cover extreme aspect ratios and small pixel budgets',
    () {
      final random = Random(4192);
      for (var i = 0; i < 1000; i++) {
        final width = 2 + random.nextInt(100000);
        final height = 2 + random.nextInt(100000);
        final budget = 4 + random.nextInt(24000000);
        final size = boundedSize(width, height, maxPixels: budget);
        expect(size.width * size.height, lessThanOrEqualTo(budget));
        expect(size.width, lessThanOrEqualTo(width));
        expect(size.height, lessThanOrEqualTo(height));
        expect(max(size.width, size.height), lessThanOrEqualTo(32768));
      }
      expect(boundedSize(100, 2, maxPixels: 4), (width: 2, height: 2));
    },
  );
  test('export settings keep scaling and JPEG compression independent', () {
    const options = ExportOptions(profile: PdfProfile.high, customQuality: 80);
    expect(options.scale, 1);
    expect(options.quality, 80);
    expect(const ExportOptions().paper, PdfPaper.document);
    expect(
      () => const ExportOptions(customQuality: 50).quality,
      throwsArgumentError,
    );
  });
  test('document JSON round-trips without cache paths', () {
    final document = ScanDocument(
      id: 'doc',
      title: 'Lease',
      createdAt: DateTime.utc(2026, 10, 26),
      updatedAt: DateTime.utc(2026, 10, 27),
      pages: [
        page('a').edited(PageRecipe(quarterTurns: 3)).withPreview('p.jpg', 1),
        page('b'),
      ],
    );
    final restored = ScanDocument.fromJson(
      jsonDecode(jsonEncode(document.toJson())) as Map<String, dynamic>,
    );
    expect(restored.title, 'Lease');
    expect(restored.createdAt, document.createdAt);
    expect(restored.pages.map((p) => p.id), ['a', 'b']);
    expect(restored.pages.first.revision, 1);
    expect(restored.pages.first.recipe.quarterTurns, 3);
    expect(restored.pages.first.previewPath, isNull);
  });

  test('edits keep the stale preview visible but not current', () {
    final rendered = page('a').withPreview('old.jpg', 0);
    expect(rendered.previewCurrent, isTrue);
    final edited = rendered.edited(rendered.recipe.copyWith(quarterTurns: 1));
    expect(edited.previewPath, 'old.jpg');
    expect(edited.previewCurrent, isFalse);
    final reviewed = page('b').reviewed();
    expect(reviewed.needsReview, isFalse);
    expect(reviewed.revision, 0);
  });

  test('page collection helpers preserve the 100-page invariant', () {
    final document = ScanDocument(
      id: 'd',
      title: '',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      pages: [page('a'), page('c')],
    );
    final added = document.adding([page('b')], at: 1);
    expect(added.pages.map((p) => p.id), ['a', 'b', 'c']);
    expect(added.removing('b').pages.map((p) => p.id), ['a', 'c']);
    expect(added.indexOf('c'), 2);
    expect(added.page('missing'), isNull);
    final full = document.copyWith(
      pages: List.generate(maxDocumentPages, (i) => page('$i')),
    );
    expect(full.isFull, isTrue);
    expect(() => full.adding([page('x')]), throwsArgumentError);
  });

  test('PDF placement: document at 300 ppi, paper fits within 8 mm', () {
    final document = pdfPlacement(2480, 3508, PdfPaper.document);
    expect(document.pageWidth, closeTo(595.2, .01));
    expect(document.width, document.pageWidth);
    final a4 = pdfPlacement(1000, 1000, PdfPaper.a4);
    expect(a4.pageWidth, closeTo(595.28, .01));
    expect(a4.width, closeTo(595.28 - 2 * 8 * 72 / 25.4, .01));
    expect(a4.y, closeTo((a4.pageHeight - a4.height) / 2, 1e-9));
    final landscape = pdfPlacement(3000, 2000, PdfPaper.letter);
    expect(landscape.pageWidth, 792);
    expect(landscape.pageHeight, 612);
    expect(landscape.width, closeTo(792 - 2 * 8 * 72 / 25.4, .01));
    expect(landscape.x, closeTo(8 * 72 / 25.4, 1e-9));
    expect(() => pdfPlacement(0, 1, PdfPaper.a4), throwsArgumentError);
  });
}
