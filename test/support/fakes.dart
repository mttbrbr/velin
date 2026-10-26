import 'dart:async';

import 'package:velin/application/dependencies.dart';
import 'package:velin/domain/contracts.dart';
import 'package:velin/domain/scan.dart';

class FakeScanner
    implements
        CameraGateway,
        ImageProcessor,
        CaptureStore,
        DraftRepository,
        ImageImporter,
        PdfWriter {
  List<String> selected = ['/picker/image.jpg'];
  int renders = 0;
  int imports = 0;
  int opens = 0;
  int closes = 0;
  int captures = 0;
  int originals = 0;
  int previews = 0;
  int? lastMaxPixels;
  int? lastQuality;
  ScanFailure? failure;
  ScanFailure? renderFailure;
  Detection? detected = Detection(
    quad: DocumentQuad(const [
      Point2(.1, .1),
      Point2(.9, .1),
      Point2(.9, .9),
      Point2(.1, .9),
    ]),
    score: .95,
  );
  Completer<void>? renderGate;
  Completer<void>? openGate;
  Completer<void>? captureGate;
  Completer<Detection?>? latestGate;
  Completer<void>? pollStarted;
  final requests =
      <
        ({
          String source,
          String jobId,
          int revision,
          PageRecipe recipe,
          double scale,
        })
      >[];
  final cancelled = <String>[];
  final deletedCache = <String>[];
  final reconciled = <Set<String>>[];
  ScanDocument? draft;
  Object? loadError;
  int draftSaves = 0;
  int draftClears = 0;
  List<PdfPageImage>? writtenPages;
  String? writtenTo;
  final sharer = FakeSharer();

  ScannerDependencies get dependencies => ScannerDependencies(
    camera: this,
    images: this,
    store: this,
    drafts: this,
    importer: this,
    pdf: this,
    sharer: sharer,
  );

  @override
  Future<void> prepare() async {}
  @override
  Future<String> allocateOriginal() async =>
      '/private/sources/capture-${originals++}.jpg';
  @override
  Future<String> allocatePreview() async =>
      '/cache/previews/preview-${previews++}.jpg';
  @override
  Future<void> deleteCached(String path) async => deletedCache.add(path);
  @override
  Future<String> allocateExportPage() async =>
      '/cache/export-pages/page-$renders.jpg';
  @override
  Future<String> allocateExport(String fileName) async =>
      '/cache/exports/$fileName.pdf';
  @override
  Future<void> clearExportStaging() async {}
  @override
  Future<void> reconcile(Set<String> keep) async => reconciled.add(keep);
  @override
  Future<String> importOriginal(String source) async =>
      '/private/sources/import-${imports++}.source';

  @override
  Future<ScanDocument?> load() async {
    if (loadError case final error?) throw error;
    return draft;
  }

  @override
  Future<void> save(ScanDocument document) async {
    draftSaves++;
    draft = document;
  }

  @override
  Future<void> clear() async {
    draftClears++;
    draft = null;
  }

  @override
  Future<List<String>> select({required int limit}) async =>
      selected.take(limit).toList();
  @override
  Future<SourceImage> inspect(String path) async {
    if (failure case final error?) throw error;
    return SourceImage(path: path, width: 2000, height: 3000);
  }

  @override
  Future<Detection?> detect(String path) async => detected;
  @override
  Future<Detection?> latestDetection() async {
    if (pollStarted case final started?) {
      if (!started.isCompleted) started.complete();
    }
    return latestGate?.future ?? detected;
  }

  @override
  Future<SourceImage> render({
    required String source,
    required String destination,
    required PageRecipe recipe,
    required double scale,
    required int quality,
    required String jobId,
    required int revision,
    int maxPixels = 24000000,
  }) async {
    renders++;
    lastMaxPixels = maxPixels;
    lastQuality = quality;
    requests.add((
      source: source,
      jobId: jobId,
      revision: revision,
      recipe: recipe,
      scale: scale,
    ));
    if (renderGate case final gate?) await gate.future;
    if (cancelled.contains(jobId)) {
      throw const ScanFailure(FailureCode.cancelled);
    }
    if (renderFailure case final error?) throw error;
    return SourceImage(
      path: destination,
      width: (1000 * scale).round(),
      height: (1500 * scale).round(),
    );
  }

  @override
  Future<CameraSession> open() async {
    opens++;
    if (openGate case final gate?) await gate.future;
    if (failure case final error?) throw error;
    return const CameraSession(
      textureId: 1,
      width: 3,
      height: 4,
      sessionId: 'session',
    );
  }

  @override
  Future<void> close() async {
    closes++;
  }

  @override
  Future<SourceImage> capture(String destination) async {
    captures++;
    if (captureGate case final gate?) await gate.future;
    return inspect(destination);
  }

  @override
  Future<void> cancel(String jobId) async => cancelled.add(jobId);
  @override
  Future<void> focus(double x, double y) async {}
  @override
  Future<void> setTorch(bool enabled) async {}

  @override
  Future<void> write(List<PdfPageImage> pages, String destination) async {
    writtenPages = pages;
    writtenTo = destination;
  }
}

class FakeSharer implements DocumentSharer {
  final saved = <String>[];
  final shared = <String>[];
  bool saveResult = true;
  @override
  Future<bool> save(String path) async {
    saved.add(path);
    return saveResult;
  }

  @override
  Future<void> share(String path) async => shared.add(path);
}

ScanPage samplePage(String id, {bool needsReview = false}) => ScanPage(
  id: id,
  sourceId: '$id.jpg',
  sourcePath: '/private/sources/$id.jpg',
  width: 2000,
  height: 3000,
  recipe: PageRecipe(),
  needsReview: needsReview,
);

ScanDocument sampleDocument(Iterable<ScanPage> pages) => ScanDocument(
  id: 'doc',
  title: '',
  createdAt: DateTime.utc(2026, 10, 26, 9, 30),
  updatedAt: DateTime.utc(2026, 10, 26, 9, 30),
  pages: pages,
);
