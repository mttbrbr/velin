import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:velin/domain/contracts.dart';
import 'package:velin/domain/scan.dart';
import 'package:velin/infrastructure/assets/private_capture_store.dart';

void main() {
  late Directory root;
  late PrivateCaptureStore store;
  setUp(() {
    root = Directory.systemTemp.createTempSync('velin-store');
    store = PrivateCaptureStore(
      excludeFromBackup: (_) async {},
      support: () async => Directory('${root.path}/support'),
      cache: () async => Directory('${root.path}/cache'),
    );
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<ScanPage> pageWithOriginal(String id) async {
    final path = await store.allocateOriginal();
    File(path).writeAsStringSync(id);
    return ScanPage(
      id: id,
      sourceId: id,
      sourcePath: path,
      width: 10,
      height: 20,
      recipe: PageRecipe(preset: ScanPreset.clean, shadowStrength: .3),
      revision: 2,
      needsReview: true,
    );
  }

  test(
    'draft stores original-relative paths and survives a moved container',
    () async {
      final page = await pageWithOriginal('a');
      await store.save(
        ScanDocument(
          id: 'doc',
          title: 'Lease',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          pages: [page],
        ),
      );
      final raw = File('${root.path}/support/velin/draft.json')
          .readAsStringSync();
      expect(raw, isNot(contains(root.path)));
      final moved = Directory('${root.path}/moved')..createSync();
      Directory('${root.path}/support').renameSync('${moved.path}/support');
      final reopened = PrivateCaptureStore(
        excludeFromBackup: (_) async {},
        support: () async => Directory('${moved.path}/support'),
        cache: () async => Directory('${root.path}/cache'),
      );
      final loaded = (await reopened.load())!;
      expect(loaded.title, 'Lease');
      final restored = loaded.pages.single;
      expect(restored.sourcePath, startsWith(moved.path));
      expect(File(restored.sourcePath).readAsStringSync(), 'a');
      expect(restored.recipe.preset, ScanPreset.clean);
      expect(restored.revision, 2);
      expect(restored.needsReview, isTrue);
      expect(restored.previewPath, isNull);
    },
  );

  test('pages whose original is missing are dropped on load', () async {
    final kept = await pageWithOriginal('a');
    final lost = await pageWithOriginal('b');
    await store.save(
      ScanDocument(
        id: 'doc',
        title: '',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        pages: [kept, lost],
      ),
    );
    File(lost.sourcePath).deleteSync();
    expect((await store.load())!.pages.map((p) => p.id), ['a']);
  });

  test('a corrupt draft is a storage failure, not an empty document', () async {
    await store.prepare();
    File('${root.path}/support/velin/draft.json').writeAsStringSync('{');
    await expectLater(store.load(), throwsA(isA<ScanFailure>()));
  });

  test('reconcile keeps referenced originals and clears caches', () async {
    final kept = await pageWithOriginal('a');
    final orphan = await pageWithOriginal('b');
    File('${orphan.sourcePath}.part').writeAsStringSync('partial');
    final preview = await store.allocatePreview();
    File(preview).writeAsStringSync('p');
    await store.reconcile({kept.sourcePath});
    expect(File(kept.sourcePath).existsSync(), isTrue);
    expect(File(orphan.sourcePath).existsSync(), isFalse);
    expect(File('${orphan.sourcePath}.part').existsSync(), isFalse);
    expect(File(preview).existsSync(), isFalse);
  });

  test('a new export replaces earlier exports', () async {
    final first = await store.allocateExport('One');
    File(first).writeAsStringSync('pdf');
    final second = await store.allocateExport('Two');
    expect(second, endsWith('/Two.pdf'));
    expect(File(first).existsSync(), isFalse);
  });

  test('export names are safe file names', () {
    expect(safePdfName('Invoice 3/4: "final"'), 'Invoice 3-4- -final-.pdf');
    expect(safePdfName('report.PDF'), 'report.pdf');
    expect(safePdfName('  '), 'Velin.pdf');
    expect(safePdfName('.hidden'), 'Velin .hidden.pdf');
    expect(safePdfName('x' * 200), '${'x' * 80}.pdf');
  });
}
