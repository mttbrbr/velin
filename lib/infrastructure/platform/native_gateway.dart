import 'package:flutter/services.dart';
import 'package:velin_native/velin_native.dart';

import '../../domain/contracts.dart';
import '../../domain/scan.dart';

final class NativeGateway implements CameraGateway, ImageProcessor {
  NativeGateway({NativeApi? api}) : api = api ?? NativeApi();
  final NativeApi api;

  Future<T> _call<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on PlatformException catch (error) {
      throw ScanFailure(
        FailureCode.values.firstWhere(
          (code) => code.name == error.code,
          orElse: () => FailureCode.processing,
        ),
      );
    } on MissingPluginException {
      throw const ScanFailure(FailureCode.unsupported);
    }
  }

  SourceImage _image(NativeImage value) =>
      SourceImage(path: value.path, width: value.width, height: value.height);
  Detection? _detection(NativeDetection? value) {
    if (value == null) return null;
    if (value.corners.length != 8 ||
        !value.score.isFinite ||
        value.score < 0 ||
        value.score > 1) {
      throw const ScanFailure(FailureCode.invalidGeometry);
    }
    try {
      return Detection(
        quad: DocumentQuad(
          List.generate(
            4,
            (i) => Point2(value.corners[i * 2], value.corners[i * 2 + 1]),
          ),
        ),
        score: value.score,
      );
    } on ArgumentError {
      throw const ScanFailure(FailureCode.invalidGeometry);
    }
  }

  @override
  Future<CameraSession> open() => _call(() async {
    final value = await api.openCamera();
    return CameraSession(
      textureId: value.textureId,
      width: value.width,
      height: value.height,
      sessionId: value.sessionId,
      rotation: value.rotation,
    );
  });
  @override
  Future<void> close() => _call(api.closeCamera);
  @override
  Future<SourceImage> capture(String destination) =>
      _call(() async => _image(await api.capture(destination)));
  @override
  Future<Detection?> latestDetection() =>
      _call(() async => _detection(await api.latestDetection()));
  @override
  Future<void> focus(double x, double y) => _call(() => api.focus(x, y));
  @override
  Future<void> setTorch(bool enabled) => _call(() => api.setTorch(enabled));
  @override
  Future<SourceImage> inspect(String path) =>
      _call(() async => _image(await api.inspect(path)));
  @override
  Future<Detection?> detect(String path) =>
      _call(() async => _detection(await api.detect(path)));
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
  }) => _call(
    () async => _image(
      await api.render(
        NativeRenderRequest(
          source: source,
          destination: destination,
          corners: recipe.quad.corners.expand((p) => [p.x, p.y]).toList(),
          quarterTurns: recipe.quarterTurns,
          preset: recipe.preset.index,
          shadowStrength: recipe.shadowStrength,
          scale: scale,
          quality: quality,
          jobId: jobId,
          revision: revision,
          maxPixels: maxPixels,
        ),
      ),
    ),
  );
  @override
  Future<void> cancel(String jobId) => _call(() => api.cancel(jobId));

  Future<bool> saveDocument(String path) => _call(() => api.saveDocument(path));
}
