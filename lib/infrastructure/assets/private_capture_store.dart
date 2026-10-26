import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/contracts.dart';
import '../../domain/scan.dart';

String newAssetId() => List.generate(
  16,
  (_) => Random.secure().nextInt(256),
).map((value) => value.toRadixString(16).padLeft(2, '0')).join();

/// Characters rejected by common filesystems and document providers.
final _unsafeName = RegExp(r'[\\/:*?"<>|\x00-\x1f]+');

String safePdfName(String title) {
  var name = title.replaceAll(_unsafeName, '-').trim();
  if (name.toLowerCase().endsWith('.pdf')) {
    name = name.substring(0, name.length - 4).trim();
  }
  if (name.length > 80) name = name.substring(0, 80).trim();
  if (name.isEmpty || name.startsWith('.')) name = 'Velin $name'.trim();
  return '$name.pdf';
}

/// Owns private originals, the draft and recreatable cache files.
///
/// The draft stores original-relative paths: iOS container paths change
/// between installs and updates.
final class PrivateCaptureStore implements CaptureStore, DraftRepository {
  PrivateCaptureStore({
    required this.excludeFromBackup,
    Future<Directory> Function()? support,
    Future<Directory> Function()? cache,
  }) : _support = support ?? getApplicationSupportDirectory,
       _cache = cache ?? getApplicationCacheDirectory;
  final Future<void> Function(String path) excludeFromBackup;
  final Future<Directory> Function() _support;
  final Future<Directory> Function() _cache;
  Directory? _root;
  Directory? _sources;
  Directory? _previews;
  Directory? _staging;
  Directory? _exports;
  Future<void>? _preparation;

  @override
  Future<void> prepare() =>
      _preparation ??= _prepare().catchError((Object error) {
        _preparation = null;
        throw error;
      });
  Future<void> _prepare() async {
    final support = await _support();
    final root = Directory('${support.path}/velin');
    await root.create(recursive: true);
    await excludeFromBackup(root.path);
    _root = root;
    _sources = await Directory('${root.path}/sources').create();
    final cache = await _cache();
    final cacheRoot = '${cache.path}/velin';
    _previews = await Directory('$cacheRoot/previews').create(recursive: true);
    _staging = await Directory('$cacheRoot/export-pages').create();
    _exports = await Directory('$cacheRoot/exports').create();
  }

  @override
  Future<String> allocateOriginal() async {
    await prepare();
    return '${_sources!.path}/${newAssetId()}.jpg';
  }

  @override
  Future<String> allocatePreview() async {
    await prepare();
    return '${_previews!.path}/${newAssetId()}.jpg';
  }

  @override
  Future<void> deleteCached(String path) async {
    await prepare();
    final file = File(path);
    if (file.parent.path != _previews!.path) return;
    try {
      await file.delete();
    } on FileSystemException {
      // Already gone: previews are recreatable.
    }
  }

  @override
  Future<String> allocateExportPage() async {
    await prepare();
    return '${_staging!.path}/${newAssetId()}.jpg';
  }

  @override
  Future<String> allocateExport(String fileName) async {
    await prepare();
    await _empty(_exports!);
    return '${_exports!.path}/${safePdfName(fileName)}';
  }

  @override
  Future<void> clearExportStaging() async {
    await prepare();
    await _empty(_staging!);
  }

  @override
  Future<void> reconcile(Set<String> keep) async {
    await prepare();
    await for (final entity in _sources!.list(followLinks: false)) {
      if (entity is File && !keep.contains(entity.path)) {
        await entity.delete();
      }
    }
    await _empty(_previews!);
    await _empty(_staging!);
  }

  Future<void> _empty(Directory directory) async {
    await for (final entity in directory.list(followLinks: false)) {
      try {
        await entity.delete(recursive: true);
      } on FileSystemException {
        // Recreatable files; a later pass retries.
      }
    }
  }

  @override
  Future<String> importOriginal(String source) async {
    await prepare();
    final file = File(source);
    if (await file.length() > 100 * 1024 * 1024) {
      throw const ScanFailure(FailureCode.resourceLimit);
    }
    final destination = '${_sources!.path}/${newAssetId()}.source';
    final temporary = File('$destination.part');
    try {
      await file.copy(temporary.path);
      final handle = await temporary.open(mode: FileMode.append);
      try {
        await handle.flush();
      } finally {
        await handle.close();
      }
      await temporary.rename(destination);
      await excludeFromBackup(destination);
      return destination;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  File get _draft => File('${_root!.path}/draft.json');

  @override
  Future<ScanDocument?> load() async {
    await prepare();
    if (!await _draft.exists()) return null;
    try {
      final json =
          jsonDecode(await _draft.readAsString()) as Map<String, dynamic>;
      final document = ScanDocument.fromJson(json);
      final pages = <ScanPage>[];
      for (final page in document.pages) {
        final path = '${_sources!.path}/${page.sourcePath}';
        if (page.sourcePath.contains('/') || !await File(path).exists()) {
          continue;
        }
        pages.add(
          ScanPage(
            id: page.id,
            sourceId: page.sourceId,
            sourcePath: path,
            width: page.width,
            height: page.height,
            recipe: page.recipe,
            revision: page.revision,
            needsReview: page.needsReview,
            analyzed: page.analyzed,
          ),
        );
      }
      return document.copyWith(pages: pages);
    } on Object {
      throw const ScanFailure(FailureCode.storage, detail: 'draft');
    }
  }

  @override
  Future<void> save(ScanDocument document) async {
    await prepare();
    final json = document.toJson();
    json['pages'] = [
      for (final page in document.pages)
        {...page.toJson(), 'sourcePath': page.sourcePath.split('/').last},
    ];
    final temporary = File('${_draft.path}.part');
    final handle = await temporary.open(mode: FileMode.write);
    try {
      await handle.writeString(jsonEncode(json));
      await handle.flush();
    } finally {
      await handle.close();
    }
    await temporary.rename(_draft.path);
  }

  @override
  Future<void> clear() async {
    await prepare();
    if (await _draft.exists()) await _draft.delete();
  }
}

final class SystemImageImporter implements ImageImporter {
  final ImagePicker _picker = ImagePicker();
  @override
  Future<List<String>> select({required int limit}) async {
    if (limit < 1) return const [];
    final images = await _picker.pickMultiImage(
      limit: limit,
      requestFullMetadata: false,
    );
    return [for (final image in images.take(limit)) image.path];
  }
}
