import 'scan.dart';

enum FailureCode {
  permissionDenied,
  permissionRestricted,
  cameraUnavailable,
  invalidImage,
  invalidGeometry,
  insufficientSpace,
  resourceLimit,
  pageLimit,
  interrupted,
  cancelled,
  unsupported,
  storage,
  processing,
}

final class ScanFailure implements Exception {
  const ScanFailure(this.code, {this.detail});
  final FailureCode code;
  final String? detail;
  @override
  String toString() => 'ScanFailure(${code.name})';
}

final class SourceImage {
  const SourceImage({
    required this.path,
    required this.width,
    required this.height,
  });
  final String path;
  final int width;
  final int height;
}

final class Detection {
  const Detection({required this.quad, required this.score});
  final DocumentQuad quad;
  final double score;
}

final class CameraSession {
  const CameraSession({
    required this.textureId,
    required this.width,
    required this.height,
    required this.sessionId,
    this.rotation = 0,
  });
  final int textureId;
  final int width;
  final int height;
  final String sessionId;
  final int rotation;
}

abstract interface class CameraGateway {
  Future<CameraSession> open();
  Future<void> close();
  Future<SourceImage> capture(String destination);
  Future<Detection?> latestDetection();
  Future<void> focus(double x, double y);
  Future<void> setTorch(bool enabled);
}

abstract interface class ImageProcessor {
  Future<SourceImage> inspect(String path);
  Future<Detection?> detect(String path);
  Future<SourceImage> render({
    required String source,
    required String destination,
    required PageRecipe recipe,
    required double scale,
    required int quality,
    required String jobId,
    required int revision,
    int maxPixels = 24000000,
  });
  Future<void> cancel(String jobId);
}

/// The single recoverable working document. There is no document library:
/// finished documents leave the app through save/share.
abstract interface class DraftRepository {
  Future<ScanDocument?> load();
  Future<void> save(ScanDocument document);
  Future<void> clear();
}

abstract interface class CaptureStore {
  Future<void> prepare();
  Future<String> allocateOriginal();
  Future<String> importOriginal(String source);
  Future<String> allocatePreview();
  Future<void> deleteCached(String path);

  /// Staging target for one rendered export page.
  Future<String> allocateExportPage();

  /// Final PDF path. Earlier exports and staged pages are removed first, so a
  /// share target outlives its sheet until the next export or launch.
  Future<String> allocateExport(String fileName);
  Future<void> clearExportStaging();

  /// Deletes originals the user explicitly discarded, plus unreferenced
  /// originals and interrupted writes. Never call with an unconfirmed [keep].
  Future<void> reconcile(Set<String> keep);
}

abstract interface class ImageImporter {
  Future<List<String>> select({required int limit});
}

final class PdfPageImage {
  const PdfPageImage({required this.path, required this.placement});
  final String path;
  final PdfPlacement placement;
}

abstract interface class PdfWriter {
  /// Streams JPEG files into [destination] without retaining every page.
  Future<void> write(List<PdfPageImage> pages, String destination);
}

abstract interface class DocumentSharer {
  /// Returns false if the user dismissed the save picker.
  Future<bool> save(String path);
  Future<void> share(String path);
}
