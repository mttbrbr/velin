import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velin/domain/contracts.dart';
import 'package:velin/domain/scan.dart';
import 'package:velin/infrastructure/platform/native_gateway.dart';
import 'package:velin_native/velin_native.dart';

class FakeApi extends NativeApi {
  NativeDetection? detection;
  NativeRenderRequest? request;
  bool deny = false;
  bool? saveResult;
  String? savedPath;
  @override
  Future<bool> saveDocument(String path) async {
    savedPath = path;
    if (saveResult case final result?) return result;
    throw PlatformException(code: 'storage', message: path);
  }

  @override
  Future<NativeImage> inspect(String path) async {
    if (deny) throw PlatformException(code: 'permissionDenied');
    return NativeImage(path: path, width: 200, height: 300);
  }

  @override
  Future<NativeDetection?> detect(String path) async => detection;
  @override
  Future<NativeImage> render(NativeRenderRequest request) async {
    this.request = request;
    return NativeImage(path: request.destination, width: 100, height: 150);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('platform failures cross the boundary as typed failures without raw details', () async {
    final api = FakeApi()..deny = true;
    await expectLater(
      NativeGateway(api: api).inspect('/private/source.jpg'),
      throwsA(
        isA<ScanFailure>().having(
          (f) => f.code,
          'code',
          FailureCode.permissionDenied,
        ),
      ),
    );
  });
  test('malformed geometry from the host is rejected', () async {
    final api = FakeApi()
      ..detection = NativeDetection(corners: [0, 0], score: .9);
    final gateway = NativeGateway(api: api);
    await expectLater(
      gateway.detect('/private/source.jpg'),
      throwsA(isA<ScanFailure>()),
    );
    api.detection = NativeDetection(
      corners: [0, 0, 1, 0, 1, 1, 0, 1],
      score: double.nan,
    );
    await expectLater(
      gateway.detect('/private/source.jpg'),
      throwsA(isA<ScanFailure>()),
    );
  });
  test(
    'render bridge carries paths, recipe, identity and allocation bounds',
    () async {
      final api = FakeApi();
      final result = await NativeGateway(api: api).render(
        source: '/private/original.jpg',
        destination: '/cache/render.jpg',
        recipe: PageRecipe(quarterTurns: 2),
        scale: .75,
        quality: 95,
        jobId: 'job',
        revision: 4,
        maxPixels: 1600000,
      );
      expect(result.path, '/cache/render.jpg');
      expect(api.request!.source, '/private/original.jpg');
      expect(api.request!.revision, 4);
      expect(api.request!.maxPixels, 1600000);
      expect(api.request!.corners, [0, 0, 1, 0, 1, 1, 0, 1]);
    },
  );
  test('save picker results and failures stay typed', () async {
    final api = FakeApi()..saveResult = false;
    final gateway = NativeGateway(api: api);
    expect(await gateway.saveDocument('/cache/exports/a.pdf'), isFalse);
    expect(api.savedPath, '/cache/exports/a.pdf');
    api.saveResult = null;
    await expectLater(
      gateway.saveDocument('/cache/exports/a.pdf'),
      throwsA(
        isA<ScanFailure>()
            .having((f) => f.code, 'code', FailureCode.storage)
            .having((f) => f.detail, 'detail', isNull),
      ),
    );
  });
}
