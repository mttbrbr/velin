import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/contracts.dart';

final class ScannerDependencies {
  const ScannerDependencies({
    required this.camera,
    required this.images,
    required this.store,
    required this.drafts,
    required this.importer,
    required this.pdf,
    required this.sharer,
  });
  final CameraGateway camera;
  final ImageProcessor images;
  final CaptureStore store;
  final DraftRepository drafts;
  final ImageImporter importer;
  final PdfWriter pdf;
  final DocumentSharer sharer;
}

final scannerDependenciesProvider = Provider<ScannerDependencies>(
  (ref) => throw StateError(
    'Scanner dependencies must be supplied at the composition root.',
  ),
);
