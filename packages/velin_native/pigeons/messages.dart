import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'packages/velin_native/lib/src/messages.g.dart',
    kotlinOut: 'packages/velin_native/android/src/main/kotlin/app/velin/nativebridge/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'app.velin.nativebridge'),
    swiftOut: 'packages/velin_native/ios/Classes/Messages.g.swift',
  ),
)
class NativeImage {
  NativeImage({required this.path, required this.width, required this.height});
  String path;
  int width;
  int height;
}

class NativeDetection {
  NativeDetection({required this.corners, required this.score});
  List<double> corners;
  double score;
}

class NativeCamera {
  NativeCamera({
    required this.textureId,
    required this.width,
    required this.height,
    required this.rotation,
    required this.sessionId,
  });
  int textureId;
  int width;
  int height;
  int rotation;
  String sessionId;
}

class NativeRenderRequest {
  NativeRenderRequest({
    required this.source,
    required this.destination,
    required this.corners,
    required this.quarterTurns,
    required this.preset,
    required this.shadowStrength,
    required this.scale,
    required this.quality,
    required this.jobId,
    required this.revision,
    required this.maxPixels,
  });
  String source;
  String destination;
  List<double> corners;
  int quarterTurns;
  int preset;
  double shadowStrength;
  double scale;
  int quality;
  String jobId;
  int revision;
  int maxPixels;
}

@HostApi()
abstract class NativeApi {
  String engineVersion();
  @async
  NativeCamera openCamera();
  @async
  void closeCamera();
  @async
  NativeImage capture(String destination);
  NativeDetection? latestDetection();
  @async
  void focus(double x, double y);
  @async
  void setTorch(bool enabled);
  @async
  NativeImage inspect(String path);
  @async
  NativeDetection? detect(String path);
  @async
  NativeImage render(NativeRenderRequest request);
  void cancel(String jobId);
  @async
  void excludeFromBackup(String directory);

  /// Presents the system "save as" picker for a private file. Returns false
  /// when the user dismisses the picker. The source file is never moved.
  @async
  bool saveDocument(String path);
}
