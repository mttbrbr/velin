import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/velin_app.dart';
import 'application/dependencies.dart';
import 'infrastructure/assets/private_capture_store.dart';
import 'infrastructure/export/streaming_pdf_writer.dart';
import 'infrastructure/platform/native_gateway.dart';
import 'infrastructure/platform/native_licenses.dart';
import 'infrastructure/platform/system_sharer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerNativeLicenses();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  PaintingBinding.instance.imageCache.maximumSizeBytes = 32 * 1024 * 1024;
  final native = NativeGateway();
  final store = PrivateCaptureStore(
    excludeFromBackup: native.api.excludeFromBackup,
  );
  runApp(
    ProviderScope(
      overrides: [
        scannerDependenciesProvider.overrideWithValue(
          ScannerDependencies(
            camera: native,
            images: native,
            store: store,
            drafts: store,
            importer: SystemImageImporter(),
            pdf: const StreamingPdfWriter(),
            sharer: SystemSharer(native),
          ),
        ),
      ],
      child: const VelinApp(),
    ),
  );
}
