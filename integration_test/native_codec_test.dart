import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:velin/domain/scan.dart';
import 'package:velin/infrastructure/platform/native_gateway.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real platform codec, JNI/ObjC++ and RGB orientation roundtrip', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final support = await getApplicationSupportDirectory();
    final directory = await Directory(
      '${support.path}/codec-test-${DateTime.now().microsecondsSinceEpoch}',
    ).create();
    addTearDown(() => directory.delete(recursive: true));
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 16, 24),
      Paint()..color = const Color(0xFFDC141E),
    );
    canvas.drawRect(
      const Rect.fromLTWH(16, 0, 16, 24),
      Paint()..color = const Color(0xFF14DC1E),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 24, 16, 24),
      Paint()..color = const Color(0xFF141EDC),
    );
    canvas.drawRect(
      const Rect.fromLTWH(16, 24, 16, 24),
      Paint()..color = Colors.white,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(32, 48);
    picture.dispose();
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    final source = File('${directory.path}/source.png');
    final original = png.buffer.asUint8List(
      png.offsetInBytes,
      png.lengthInBytes,
    );
    await source.writeAsBytes(original, flush: true);
    final gateway = NativeGateway();
    await gateway.api.excludeFromBackup(directory.path);
    expect(await gateway.api.engineVersion(), 'velin-core/1;opencv/4.14.0');
    final info = await gateway.inspect(source.path);
    expect((info.width, info.height), (32, 48));
    final output = await gateway.render(
      source: source.path,
      destination: '${directory.path}/render.jpg',
      recipe: PageRecipe(preset: ScanPreset.original, quarterTurns: 1),
      scale: 1,
      quality: 100,
      jobId: 'codec-test-${DateTime.now().microsecondsSinceEpoch}',
      revision: 1,
    );
    expect((output.width, output.height), (48, 32));
    expect(await source.readAsBytes(), orderedEquals(original));
    final codec = await ui.instantiateImageCodec(
      await File(output.path).readAsBytes(),
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    final pixels = (await frame.image.toByteData())!;
    frame.image.dispose();
    List<int> pixel(int x, int y) =>
        List.generate(3, (c) => pixels.getUint8((y * 48 + x) * 4 + c));
    final blue = pixel(12, 8),
        red = pixel(36, 8),
        white = pixel(12, 24),
        green = pixel(36, 24);
    expect(blue[2], greaterThan(180));
    expect(blue[0], lessThan(60));
    expect(red[0], greaterThan(180));
    expect(red[2], lessThan(60));
    expect(white.every((c) => c > 220), isTrue);
    expect(green[1], greaterThan(180));
    expect(green[0], lessThan(60));
  });
}
