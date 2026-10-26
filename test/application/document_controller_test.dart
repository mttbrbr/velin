import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velin/application/camera_controller.dart';
import 'package:velin/application/dependencies.dart';
import 'package:velin/application/document_controller.dart';
import 'package:velin/domain/contracts.dart';
import 'package:velin/domain/scan.dart';

import '../support/fakes.dart';

/// Lets queued microtasks and fake async work settle.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeScanner fake;
  late ProviderContainer container;
  DocumentController documents() => container.read(documentProvider.notifier);
  DocumentState state() => container.read(documentProvider);

  ProviderContainer create(FakeScanner native) {
    final local = ProviderContainer(
      overrides: [
        scannerDependenciesProvider.overrideWithValue(native.dependencies),
      ],
    );
    local.listen(documentProvider, (_, _) {});
    return local;
  }

  setUp(() async {
    fake = FakeScanner();
    container = create(fake);
    await settle();
  });
  tearDown(() => container.dispose());

  test('starts empty and reconciles nothing to keep without a draft', () {
    expect(state().restoring, isFalse);
    expect(state().pages, isEmpty);
    expect(fake.reconciled, [<String>{}]);
  });

  test(
    'restores the draft, keeps its originals and re-renders previews',
    () async {
      final native = FakeScanner()
        ..draft = sampleDocument([samplePage('a'), samplePage('b')]);
      final local = create(native);
      addTearDown(local.dispose);
      await settle();
      expect(local.read(documentProvider).pages.map((p) => p.id), ['a', 'b']);
      expect(native.reconciled.single, {
        '/private/sources/a.jpg',
        '/private/sources/b.jpg',
      });
      expect(
        local.read(documentProvider).pages.every((p) => p.previewCurrent),
        isTrue,
      );
    },
  );

  test('an unreadable draft never deletes originals', () async {
    final native = FakeScanner()
      ..loadError = const ScanFailure(FailureCode.storage);
    final local = create(native);
    addTearDown(local.dispose);
    await settle();
    expect(native.reconciled, isEmpty);
    expect(local.read(documentProvider).failure!.code, FailureCode.storage);
    expect(local.read(documentProvider).restoring, isFalse);
  });

  test(
    'multi-image import appends pages, detects, renders and persists',
    () async {
      fake.selected = ['/picker/1.jpg', '/picker/2.jpg', '/picker/3.jpg'];
      await documents().importImages();
      await settle();
      final pages = state().pages;
      expect(pages, hasLength(3));
      expect(pages.map((p) => p.sourcePath).toSet(), hasLength(3));
      // Uncalibrated geometry scores still require explicit review.
      expect(pages.every((p) => p.needsReview && p.analyzed), isTrue);
      expect(pages.first.recipe.quad.corners.first, const Point2(.1, .1));
      expect(pages.every((p) => p.previewCurrent), isTrue);
      expect(fake.lastMaxPixels, 1600000);
      expect(fake.draft!.pages, hasLength(3));
    },
  );

  test('import is bounded by the 100-page limit', () async {
    fake.selected = List.generate(150, (i) => '/picker/$i.jpg');
    await documents().importImages();
    expect(state().pages, hasLength(maxDocumentPages));
    await documents().importImages();
    expect(state().failure!.code, FailureCode.pageLimit);
    expect(state().pages, hasLength(maxDocumentPages));
  });

  test(
    'consecutive captures keep the camera open and add durable pages',
    () async {
      final camera = container.listen(cameraProvider, (_, _) {});
      addTearDown(camera.close);
      final controller = container.read(cameraProvider.notifier);
      documents().pauseProcessing(true);
      await controller.setActive(true);
      expect(await controller.takePicture(), isTrue);
      expect(await controller.takePicture(), isTrue);
      expect(fake.captures, 2);
      expect(fake.closes, 0);
      expect(container.read(cameraProvider).session, isNotNull);
      expect(fake.draft!.pages, hasLength(2));
      // Rendering waits while the camera owns the device.
      expect(fake.renders, 0);
      documents().pauseProcessing(false);
      await settle();
      expect(fake.renders, 2);
    },
  );

  test('new pages inherit the latest style', () async {
    await documents().importImages();
    await settle();
    final first = state().pages.single;
    documents().setPreset(first.id, ScanPreset.blackAndWhite);
    await documents().importImages();
    await settle();
    expect(state().pages.last.recipe.preset, ScanPreset.blackAndWhite);
  });

  test(
    'an edit during rendering cancels the job and drops the stale preview',
    () async {
      await documents().importImages();
      await settle();
      final page = state().pages.single;
      fake.renderGate = Completer<void>();
      documents().rotate(page.id);
      await settle();
      final job = fake.requests.last.jobId;
      documents().rotate(page.id);
      expect(fake.cancelled, contains(job));
      fake.renderGate!.complete();
      await settle();
      final current = state().pages.single;
      expect(current.revision, page.revision + 2);
      expect(current.previewCurrent, isTrue);
      expect(fake.requests.last.revision, current.revision);
      expect(fake.requests.last.recipe.quarterTurns, 2);
    },
  );

  test('a failed render is reported and retried only on request', () async {
    fake.renderFailure = const ScanFailure(FailureCode.processing);
    await documents().importImages();
    await settle();
    final page = state().pages.single;
    expect(state().failed(page), isTrue);
    final attempts = fake.renders;
    await settle();
    expect(fake.renders, attempts);
    fake.renderFailure = null;
    documents().retry(page.id);
    await settle();
    expect(state().pages.single.previewCurrent, isTrue);
  });

  test('confirming edges clears review without a new revision', () async {
    await documents().importImages();
    await settle();
    final page = state().pages.single;
    final renders = fake.renders;
    documents().confirmEdges(page.id);
    await settle();
    expect(state().pages.single.needsReview, isFalse);
    expect(state().pages.single.revision, page.revision);
    expect(fake.renders, renders);
  });

  test('delete can be undone and keeps the original on disk', () async {
    fake.selected = ['/picker/1.jpg', '/picker/2.jpg'];
    await documents().importImages();
    await settle();
    final removed = documents().removePage(state().pages.first.id)!;
    expect(state().pages, hasLength(1));
    documents().restorePage(removed.page, removed.index);
    expect(state().pages.first.id, removed.page.id);
    expect(fake.reconciled, hasLength(1));
  });

  test('moving pages uses final positions', () async {
    fake.selected = ['/picker/1.jpg', '/picker/2.jpg', '/picker/3.jpg'];
    await documents().importImages();
    final ids = state().pages.map((p) => p.id).toList();
    documents().movePage(0, 2);
    expect(state().pages.map((p) => p.id), [ids[1], ids[2], ids[0]]);
    documents().movePage(2, 0);
    expect(state().pages.map((p) => p.id), ids);
  });

  test('apply style to all keeps each page geometry', () async {
    fake.selected = ['/picker/1.jpg', '/picker/2.jpg'];
    await documents().importImages();
    await settle();
    final first = state().pages.first;
    final quad = DocumentQuad(const [
      Point2(.2, .2),
      Point2(.8, .2),
      Point2(.8, .8),
      Point2(.2, .8),
    ]);
    documents().setEdges(state().pages.last.id, quad);
    documents().setPreset(first.id, ScanPreset.clean);
    documents().applyStyleToAll(first.id);
    final last = state().pages.last;
    expect(last.recipe.preset, ScanPreset.clean);
    expect(last.recipe.shadowStrength, .3);
    expect(last.recipe.quad.corners, quad.corners);
  });

  test(
    'export renders every page from its original at the profile scale',
    () async {
      fake.selected = ['/picker/1.jpg', '/picker/2.jpg'];
      await documents().importImages();
      await settle();
      final previews = fake.renders;
      final path = await documents().export(
        const ExportOptions(paper: PdfPaper.a4, profile: PdfProfile.compact),
        name: 'Invoice',
      );
      expect(path, '/cache/exports/Invoice.pdf');
      final exportRequests = fake.requests.skip(previews).toList();
      expect(exportRequests.map((r) => r.source), [
        for (final page in state().pages) page.sourcePath,
      ]);
      expect(exportRequests.every((r) => r.scale == .5), isTrue);
      expect(fake.lastQuality, 80);
      expect(fake.lastMaxPixels, 24000000);
      expect(fake.writtenPages, hasLength(2));
      // A4 portrait regardless of the compact profile's pixel size.
      expect(
        fake.writtenPages!.first.placement.pageWidth,
        closeTo(595.28, .01),
      );
      expect(state().exporting, isFalse);
    },
  );

  test('a cancelled export writes nothing and reports no failure', () async {
    fake.selected = ['/picker/1.jpg', '/picker/2.jpg'];
    await documents().importImages();
    await settle();
    fake.renderGate = Completer<void>();
    final failureId = state().failureId;
    final export = documents().export(const ExportOptions(), name: 'x');
    await settle();
    expect(state().export!.total, 2);
    documents().cancelExport();
    fake.renderGate!.complete();
    expect(await export, isNull);
    expect(fake.writtenPages, isNull);
    expect(state().failureId, failureId);
    expect(state().exporting, isFalse);
  });

  test('save and share go through the system sharer', () async {
    expect(await documents().save('/cache/exports/a.pdf'), isTrue);
    await documents().share('/cache/exports/a.pdf');
    expect(fake.sharer.saved, ['/cache/exports/a.pdf']);
    expect(fake.sharer.shared, ['/cache/exports/a.pdf']);
    fake.sharer.saveResult = false;
    expect(await documents().save('/cache/exports/a.pdf'), isFalse);
  });

  test('discard clears the draft and releases every original', () async {
    await documents().importImages();
    await settle();
    await documents().discard();
    expect(state().document, isNull);
    expect(fake.draft, isNull);
    expect(fake.reconciled.last, isEmpty);
  });

  test('camera permission failure becomes actionable state', () async {
    fake.failure = const ScanFailure(FailureCode.permissionDenied);
    final subscription = container.listen(cameraProvider, (_, _) {});
    addTearDown(subscription.close);
    await container.read(cameraProvider.notifier).setActive(true);
    expect(
      container.read(cameraProvider).failure!.code,
      FailureCode.permissionDenied,
    );
    expect(container.read(cameraProvider).opening, isFalse);
  });

  test(
    'backgrounding during camera opening closes the eventual session',
    () async {
      fake.openGate = Completer<void>();
      final subscription = container.listen(cameraProvider, (_, _) {});
      addTearDown(subscription.close);
      final controller = container.read(cameraProvider.notifier);
      final opening = controller.setActive(true);
      final closing = controller.setActive(false);
      fake.openGate!.complete();
      await Future.wait([opening, closing]);
      expect(container.read(cameraProvider).session, isNull);
      expect(fake.opens, 1);
      expect(fake.closes, 1);
    },
  );

  test(
    'late camera open is released after its controller is disposed',
    () async {
      final native = FakeScanner()..openGate = Completer<void>();
      final local = create(native);
      local.listen(cameraProvider, (_, _) {});
      final opening = local.read(cameraProvider.notifier).setActive(true);
      local.dispose();
      native.openGate!.complete();
      await opening;
      expect(native.closes, 2);
    },
  );

  test('late overlay metadata cannot clear an in-flight capture', () async {
    fake.latestGate = Completer<Detection?>();
    fake.pollStarted = Completer<void>();
    final subscription = container.listen(cameraProvider, (_, _) {});
    addTearDown(subscription.close);
    final controller = container.read(cameraProvider.notifier);
    await controller.setActive(true);
    await fake.pollStarted!.future.timeout(const Duration(seconds: 5));
    fake.captureGate = Completer<void>();
    final capture = controller.takePicture();
    expect(container.read(cameraProvider).capturing, isTrue);
    fake.latestGate!.complete(fake.detected);
    await settle();
    expect(container.read(cameraProvider).capturing, isTrue);
    fake.captureGate!.complete();
    expect(await capture, isTrue);
    expect(container.read(cameraProvider).capturing, isFalse);
  });
}
