import 'dart:async';
import 'dart:developer';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/contracts.dart';
import '../domain/scan.dart';
import 'dependencies.dart';
import 'serial_queue.dart';

final documentProvider = NotifierProvider<DocumentController, DocumentState>(
  DocumentController.new,
);

final class ExportProgress {
  const ExportProgress({required this.done, required this.total});
  final int done;
  final int total;
}

final class DocumentState {
  const DocumentState({
    this.document,
    this.restoring = false,
    this.importing = false,
    this.failure,
    this.failureId = 0,
    this.export,
    this.working,
    this.failedRenders = const {},
  });
  final ScanDocument? document;
  final bool restoring;
  final bool importing;

  /// The latest failure; [failureId] changes once per reported failure.
  final ScanFailure? failure;
  final int failureId;
  final ExportProgress? export;

  /// Page id whose preview is currently rendering.
  final String? working;

  /// Page id -> revision whose preview failed; retried after the next edit.
  final Map<String, int> failedRenders;

  List<ScanPage> get pages => document?.pages ?? const [];
  bool get exporting => export != null;
  int get remaining => maxDocumentPages - pages.length;
  bool failed(ScanPage page) => failedRenders[page.id] == page.revision;
  bool pending(ScanPage page) =>
      !failed(page) && (!page.analyzed || !page.previewCurrent);

  DocumentState copyWith({
    ScanDocument? document,
    bool clearDocument = false,
    bool? restoring,
    bool? importing,
    ScanFailure? failure,
    ExportProgress? export,
    bool clearExport = false,
    String? working,
    bool clearWorking = false,
    Map<String, int>? failedRenders,
  }) => DocumentState(
    document: clearDocument ? null : document ?? this.document,
    restoring: restoring ?? this.restoring,
    importing: importing ?? this.importing,
    failure: failure ?? this.failure,
    failureId: failure == null ? failureId : failureId + 1,
    export: clearExport ? null : export ?? this.export,
    working: clearWorking ? null : working ?? this.working,
    failedRenders: failedRenders ?? this.failedRenders,
  );
}

/// Owns the single working document: captures/imports append pages, edits
/// bump page revisions, and one serial worker renders stale previews.
///
/// Every native image call goes through [_images]; the engine accepts one
/// image job at a time.
class DocumentController extends Notifier<DocumentState> {
  final String _session =
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
  final SerialQueue _images = SerialQueue(capacity: maxDocumentPages * 2);
  int _epoch = 0;
  int _ids = 0;
  bool _paused = false;
  bool _pumping = false;
  bool _dirty = false;
  Future<void>? _saving;
  String? _priority;
  String? _job;
  ({String page, int revision})? _rendering;
  bool _exportCancelled = false;
  final Completer<void> _ready = Completer<void>();
  ScannerDependencies get _deps => ref.read(scannerDependenciesProvider);

  @override
  DocumentState build() {
    final images = _deps.images;
    ref.onDispose(() {
      _epoch++;
      if (_job case final job?) {
        unawaited(images.cancel(job).catchError((Object _) {}));
      }
    });
    unawaited(Future.microtask(_restore));
    return const DocumentState(restoring: true);
  }

  Future<void> _restore() async {
    ScanDocument? document;
    try {
      document = await _deps.drafts.load();
      // Reconcile only against a successfully loaded draft; an unreadable
      // draft must never cause its originals to be deleted.
      await _deps.store.reconcile({
        for (final page in document?.pages ?? const <ScanPage>[])
          page.sourcePath,
      });
      if (document != null && document.pages.isEmpty) {
        await _deps.drafts.clear();
        document = null;
      }
    } on ScanFailure catch (error) {
      if (ref.mounted) state = state.copyWith(failure: error);
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(failure: const ScanFailure(FailureCode.storage));
      }
    }
    if (!ref.mounted) return;
    state = state.copyWith(document: document, restoring: false);
    if (!_ready.isCompleted) _ready.complete();
    unawaited(_pump());
  }

  /// Completes when the draft on disk reflects the current state.
  Future<void> flushed() async {
    for (var saving = _saving; saving != null; saving = _saving) {
      await saving;
    }
  }

  void _persist() {
    _dirty = true;
    _saving ??= _flush();
  }

  Future<void> _flush() async {
    try {
      while (_dirty) {
        _dirty = false;
        final document = state.document;
        try {
          if (document == null || document.pages.isEmpty) {
            await _deps.drafts.clear();
          } else {
            await _deps.drafts.save(document);
          }
        } on Object {
          if (ref.mounted) {
            state = state.copyWith(
              failure: const ScanFailure(FailureCode.storage),
            );
          }
        }
      }
    } finally {
      _saving = null;
    }
  }

  void _setDocument(ScanDocument document) {
    state = state.copyWith(
      document: document.copyWith(updatedAt: DateTime.now()),
    );
    _persist();
    unawaited(_pump());
  }

  ScanDocument _documentOrNew() {
    if (state.document case final document?) return document;
    final now = DateTime.now();
    return ScanDocument(
      id: _newId(),
      title: '',
      createdAt: now,
      updatedAt: now,
    );
  }

  String _newId() => '$_session-${_ids++}';

  ScanPage _newPage(SourceImage source) {
    final last = state.pages.lastOrNull?.recipe;
    return ScanPage(
      id: _newId(),
      sourceId: source.path.split('/').last,
      sourcePath: source.path,
      width: source.width,
      height: source.height,
      // New pages inherit the latest style; geometry comes from detection.
      recipe: PageRecipe(
        preset: last?.preset ?? ScanPreset.natural,
        shadowStrength: last?.shadowStrength ?? 0,
      ),
      // Geometry scores are not calibrated probabilities. The real-photo
      // development corpus has not met acceptance; require explicit review.
      needsReview: true,
      analyzed: false,
    );
  }

  /// Adds a committed original. Completes after the draft referencing it is
  /// durable, so the caller may acknowledge the capture.
  Future<bool> addSource(SourceImage source) async {
    await _ready.future;
    if (!ref.mounted) return false;
    final document = _documentOrNew();
    if (document.isFull) {
      state = state.copyWith(failure: const ScanFailure(FailureCode.pageLimit));
      return false;
    }
    _setDocument(document.adding([_newPage(source)]));
    await flushed();
    return true;
  }

  Future<void> importImages() async {
    if (state.importing || state.exporting) return;
    await _ready.future;
    if (!ref.mounted) return;
    if (state.remaining <= 0) {
      state = state.copyWith(failure: const ScanFailure(FailureCode.pageLimit));
      return;
    }
    state = state.copyWith(importing: true);
    try {
      final selected = await _deps.importer.select(limit: state.remaining);
      for (final path in selected.take(state.remaining)) {
        final original = await _deps.store.importOriginal(path);
        final source = await _images.run(() => _deps.images.inspect(original));
        if (!ref.mounted) return;
        await addSource(source);
      }
    } on ScanFailure catch (error) {
      if (ref.mounted) state = state.copyWith(failure: error);
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(
          failure: const ScanFailure(FailureCode.invalidImage),
        );
      }
    } finally {
      if (ref.mounted) state = state.copyWith(importing: false);
    }
  }

  void editPage(
    String pageId,
    PageRecipe Function(PageRecipe) change, {
    bool? needsReview,
    bool? analyzed,
  }) {
    final document = state.document;
    final page = document?.page(pageId);
    if (document == null || page == null || state.exporting) return;
    final edited = page.edited(
      change(page.recipe),
      needsReview: needsReview,
      analyzed: analyzed,
    );
    if (_rendering case (page: final id, revision: final _) when id == pageId) {
      if (_job case final job?) {
        unawaited(_deps.images.cancel(job).catchError((Object _) {}));
      }
    }
    _priority = pageId;
    _setDocument(document.replacing(edited));
  }

  void setEdges(String pageId, DocumentQuad quad) => editPage(
    pageId,
    (recipe) => recipe.copyWith(quad: quad),
    needsReview: false,
    analyzed: true,
  );

  /// Explicit user acceptance of the proposed edges; no new render needed.
  void confirmEdges(String pageId) {
    final document = state.document;
    final page = document?.page(pageId);
    if (document == null || page == null || !page.analyzed) return;
    _setDocument(document.replacing(page.reviewed()));
  }

  void rotate(String pageId) => editPage(
    pageId,
    (recipe) => recipe.copyWith(quarterTurns: (recipe.quarterTurns + 1) % 4),
  );

  void setPreset(String pageId, ScanPreset preset) => editPage(
    pageId,
    (recipe) => recipe.copyWith(
      preset: preset,
      shadowStrength: preset == ScanPreset.clean ? .3 : 0,
    ),
  );

  void setShadow(String pageId, double strength) =>
      editPage(pageId, (recipe) => recipe.copyWith(shadowStrength: strength));

  /// Applies the style of [pageId] to every other page; geometry is kept.
  void applyStyleToAll(String pageId) {
    final document = state.document;
    final style = document?.page(pageId)?.recipe;
    if (document == null || style == null || state.exporting) return;
    var next = document;
    for (final page in document.pages) {
      if (page.recipe.preset == style.preset &&
          page.recipe.shadowStrength == style.shadowStrength) {
        continue;
      }
      next = next.replacing(
        page.edited(
          page.recipe.copyWith(
            preset: style.preset,
            shadowStrength: style.shadowStrength,
          ),
        ),
      );
    }
    _setDocument(next);
  }

  /// Removes a page from the document. Its original stays on disk until the
  /// document is discarded or the next launch, so [restorePage] can undo.
  ({ScanPage page, int index})? removePage(String pageId) {
    final document = state.document;
    final index = document?.indexOf(pageId) ?? -1;
    if (document == null || index < 0 || state.exporting) return null;
    final page = document.pages[index];
    _setDocument(document.removing(pageId));
    return (page: page, index: index);
  }

  void restorePage(ScanPage page, int index) {
    final document = _documentOrNew();
    if (document.isFull || document.page(page.id) != null) return;
    _setDocument(
      document.adding([page], at: index.clamp(0, document.pages.length)),
    );
  }

  /// Moves a page so it ends at index [to] (final position).
  void movePage(int from, int to) {
    final document = state.document;
    if (document == null || state.exporting || from == to) return;
    _setDocument(document.reorder(from, to > from ? to + 1 : to));
  }

  void rename(String title) {
    final document = state.document;
    if (document == null || document.title == title) return;
    _setDocument(document.copyWith(title: title));
  }

  /// Renders the visible page first.
  void prioritize(String pageId) {
    _priority = pageId;
  }

  /// Suspends background rendering while the camera needs the device.
  void pauseProcessing(bool paused) {
    _paused = paused;
    if (!paused) unawaited(_pump());
  }

  void retry(String pageId) {
    state = state.copyWith(
      failedRenders: {...state.failedRenders}..remove(pageId),
    );
    _priority = pageId;
    unawaited(_pump());
  }

  /// Ends the document: deletes the draft and the originals the user chose
  /// to discard. Only call after explicit user confirmation.
  Future<void> discard() async {
    if (state.exporting) return;
    _epoch++;
    if (_job case final job?) {
      unawaited(_deps.images.cancel(job).catchError((Object _) {}));
    }
    state = DocumentState(failure: state.failure, failureId: state.failureId);
    _persist();
    await flushed();
    try {
      await _deps.store.reconcile(const {});
    } on Object {
      // Files are reconciled again at the next launch.
    }
  }

  ScanPage? _nextPage() {
    final pages = state.pages;
    if (_priority case final id?) {
      final page = state.document?.page(id);
      if (page != null && state.pending(page)) return page;
    }
    for (final page in pages) {
      if (state.pending(page)) return page;
    }
    return null;
  }

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (ref.mounted && !_paused && !state.restoring) {
        final page = _nextPage();
        if (page == null) break;
        await _process(page);
      }
    } finally {
      _pumping = false;
      if (ref.mounted) state = state.copyWith(clearWorking: true);
    }
  }

  Future<void> _process(ScanPage page) async {
    final epoch = _epoch;
    state = state.copyWith(working: page.id);
    try {
      var current = page;
      if (!current.analyzed) {
        final found = await _images.run(
          () => _deps.images.detect(current.sourcePath),
        );
        final latest = state.document?.page(page.id);
        if (!ref.mounted || epoch != _epoch || latest == null) return;
        if (!latest.analyzed) {
          current = latest.edited(
            latest.recipe.copyWith(quad: found?.quad),
            analyzed: true,
          );
          state = state.copyWith(document: state.document!.replacing(current));
          _persist();
        } else {
          current = latest;
        }
      }
      if (current.previewCurrent) return;
      final job = 'preview-$_session-${current.id}-${current.revision}';
      final trace = TimelineTask()
        ..start(
          'velin.render',
          arguments: {
            'sourcePixels': current.width * current.height,
            'revision': current.revision,
          },
        );
      try {
        final preview = await _images.run(() async {
          _job = job;
          _rendering = (page: current.id, revision: current.revision);
          return _deps.images.render(
            source: current.sourcePath,
            destination: await _deps.store.allocatePreview(),
            recipe: current.recipe,
            scale: 1,
            maxPixels: 1600000,
            quality: 88,
            jobId: job,
            revision: current.revision,
          );
        });
        final latest = state.document?.page(current.id);
        if (!ref.mounted || epoch != _epoch || latest == null) {
          unawaited(_deps.store.deleteCached(preview.path));
          return;
        }
        // withPreview discards results for an older revision.
        final next = latest.withPreview(preview.path, current.revision);
        if (identical(next, latest)) {
          unawaited(_deps.store.deleteCached(preview.path));
          return;
        }
        if (latest.previewPath case final old?) {
          unawaited(_deps.store.deleteCached(old));
        }
        state = state.copyWith(document: state.document!.replacing(next));
      } finally {
        trace.finish();
        if (_job == job) {
          _job = null;
          _rendering = null;
        }
      }
    } on ScanFailure catch (error) {
      if (!ref.mounted || epoch != _epoch) return;
      final latest = state.document?.page(page.id);
      if (error.code == FailureCode.cancelled &&
          latest != null &&
          latest.revision != page.revision) {
        return;
      }
      _markFailed(page.id, error);
    } on Object {
      if (!ref.mounted || epoch != _epoch) return;
      _markFailed(page.id, const ScanFailure(FailureCode.processing));
    }
  }

  void _markFailed(String pageId, ScanFailure error) {
    final latest = state.document?.page(pageId);
    if (latest == null) return;
    state = state.copyWith(
      failure: error,
      failedRenders: {...state.failedRenders, pageId: latest.revision},
    );
  }

  /// Renders every page from its original and writes a PDF. Returns the
  /// private file path, or null if cancelled.
  Future<String?> export(ExportOptions options, {required String name}) async {
    final document = state.document;
    if (document == null || document.pages.isEmpty || state.exporting) {
      return null;
    }
    final epoch = _epoch;
    _exportCancelled = false;
    // Snapshot: later edits do not change an export in progress.
    final pages = document.pages;
    state = state.copyWith(
      export: ExportProgress(done: 0, total: pages.length),
    );
    final store = _deps.store;
    try {
      await store.clearExportStaging();
      final images = <PdfPageImage>[];
      for (final page in pages) {
        if (_exportCancelled || epoch != _epoch) {
          throw const ScanFailure(FailureCode.cancelled);
        }
        final job = 'export-$_session-${page.id}-${page.revision}';
        final rendered = await _images.run(() async {
          _job = job;
          return _deps.images.render(
            source: page.sourcePath,
            destination: await store.allocateExportPage(),
            recipe: page.recipe,
            scale: options.scale,
            maxPixels: 24000000,
            quality: options.quality,
            jobId: job,
            revision: page.revision,
          );
        });
        // Paper size derives from the full rectified size, not the profile.
        images.add(
          PdfPageImage(
            path: rendered.path,
            placement: pdfPlacement(
              (rendered.width / options.scale).round(),
              (rendered.height / options.scale).round(),
              options.paper,
            ),
          ),
        );
        if (ref.mounted) {
          state = state.copyWith(
            export: ExportProgress(done: images.length, total: pages.length),
          );
        }
      }
      if (_exportCancelled) throw const ScanFailure(FailureCode.cancelled);
      final destination = await store.allocateExport(name);
      await _deps.pdf.write(images, destination);
      return _exportCancelled ? null : destination;
    } on ScanFailure catch (error) {
      if (error.code != FailureCode.cancelled && ref.mounted) {
        state = state.copyWith(failure: error);
      }
      return null;
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(
          failure: const ScanFailure(FailureCode.processing),
        );
      }
      return null;
    } finally {
      if (_job?.startsWith('export-') ?? false) _job = null;
      unawaited(store.clearExportStaging().catchError((Object _) {}));
      if (ref.mounted) state = state.copyWith(clearExport: true);
      unawaited(_pump());
    }
  }

  void cancelExport() {
    if (!state.exporting) return;
    _exportCancelled = true;
    if (_job case final job?) {
      unawaited(_deps.images.cancel(job).catchError((Object _) {}));
    }
  }

  Future<bool> save(String path) async {
    try {
      return await _deps.sharer.save(path);
    } on ScanFailure catch (error) {
      if (ref.mounted) state = state.copyWith(failure: error);
      return false;
    }
  }

  Future<bool> share(String path) async {
    try {
      await _deps.sharer.share(path);
      return true;
    } on ScanFailure catch (error) {
      if (ref.mounted) state = state.copyWith(failure: error);
      return false;
    }
  }
}
