import 'dart:math' as math;

const maxDocumentPages = 100;
const engineVersion = 1;

enum ScanPreset { original, natural, clean, grayscale, blackAndWhite }

enum PdfPaper { document, a4, letter }

enum PdfProfile { compact, balanced, high }

final class Point2 {
  const Point2(this.x, this.y);
  final double x;
  final double y;

  bool get isNormalized =>
      x.isFinite && y.isFinite && x >= 0 && x <= 1 && y >= 0 && y <= 1;

  Point2 clamped() => Point2(x.clamp(0, 1), y.clamp(0, 1));
  List<double> toJson() => [x, y];

  @override
  bool operator ==(Object other) =>
      other is Point2 && x == other.x && y == other.y;
  @override
  int get hashCode => Object.hash(x, y);
}

/// Clockwise in upright source coordinates; never in preview/widget coordinates.
final class DocumentQuad {
  DocumentQuad(Iterable<Point2> corners)
    : corners = List.unmodifiable(corners) {
    if (!_isValid(this.corners)) {
      throw ArgumentError(
        'A document requires four normalized convex corners.',
      );
    }
  }

  factory DocumentQuad.fullImage() => DocumentQuad(const [
    Point2(0, 0),
    Point2(1, 0),
    Point2(1, 1),
    Point2(0, 1),
  ]);

  factory DocumentQuad.fromJson(List<dynamic> json) => DocumentQuad(
    json.map(
      (point) => Point2(
        ((point as List<dynamic>)[0] as num).toDouble(),
        (point[1] as num).toDouble(),
      ),
    ),
  );

  final List<Point2> corners;

  static bool _isValid(List<Point2> p) {
    if (p.length != 4 || p.any((v) => !v.isNormalized)) return false;
    var area = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = p[i], b = p[(i + 1) % 4], c = p[(i + 2) % 4];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross <= 1e-8) return false;
      area += a.x * b.y - b.x * a.y;
    }
    return area / 2 >= .0025;
  }

  DocumentQuad? replacing(int index, Point2 point) {
    RangeError.checkValidIndex(index, corners);
    final next = [...corners]..[index] = point.clamped();
    return _isValid(next) ? DocumentQuad(next) : null;
  }

  List<List<double>> toJson() => corners.map((p) => p.toJson()).toList();
}

final class PageRecipe {
  PageRecipe({
    DocumentQuad? quad,
    this.quarterTurns = 0,
    this.preset = ScanPreset.natural,
    this.shadowStrength = 0,
    this.version = engineVersion,
  }) : quad = quad ?? DocumentQuad.fullImage() {
    if (quarterTurns < 0 ||
        quarterTurns > 3 ||
        !shadowStrength.isFinite ||
        shadowStrength < 0 ||
        shadowStrength > 1 ||
        version != engineVersion) {
      throw ArgumentError('Unsupported recipe parameters.');
    }
  }

  factory PageRecipe.fromJson(Map<String, dynamic> json) => PageRecipe(
    quad: DocumentQuad.fromJson(json['quad'] as List<dynamic>),
    quarterTurns: json['quarterTurns'] as int,
    preset: ScanPreset.values.byName(json['preset'] as String),
    shadowStrength: (json['shadowStrength'] as num).toDouble(),
    version: json['version'] as int,
  );

  final DocumentQuad quad;
  final int quarterTurns;
  final ScanPreset preset;
  final double shadowStrength;
  final int version;

  PageRecipe copyWith({
    DocumentQuad? quad,
    int? quarterTurns,
    ScanPreset? preset,
    double? shadowStrength,
  }) => PageRecipe(
    quad: quad ?? this.quad,
    quarterTurns: quarterTurns ?? this.quarterTurns,
    preset: preset ?? this.preset,
    shadowStrength: shadowStrength ?? this.shadowStrength,
  );

  Map<String, dynamic> toJson() => {
    'version': version,
    'quad': quad.toJson(),
    'quarterTurns': quarterTurns,
    'preset': preset.name,
    'shadowStrength': shadowStrength,
  };
}

final class ScanPage {
  const ScanPage({
    required this.id,
    required this.sourceId,
    required this.sourcePath,
    required this.width,
    required this.height,
    required this.recipe,
    this.revision = 0,
    this.needsReview = false,
    this.analyzed = true,
    this.previewPath,
    this.previewRevision,
  });

  factory ScanPage.fromJson(Map<String, dynamic> json) => ScanPage(
    id: json['id'] as String,
    sourceId: json['sourceId'] as String,
    sourcePath: json['sourcePath'] as String,
    width: json['width'] as int,
    height: json['height'] as int,
    recipe: PageRecipe.fromJson(json['recipe'] as Map<String, dynamic>),
    revision: json['revision'] as int,
    needsReview: json['needsReview'] as bool,
    analyzed: json['analyzed'] as bool,
  );

  final String id;
  final String sourceId;
  final String sourcePath;
  final int width;
  final int height;
  final PageRecipe recipe;
  final int revision;
  final bool needsReview;

  /// False until the still-image detector has proposed initial geometry.
  final bool analyzed;
  final String? previewPath;

  /// Revision [previewPath] was rendered from; older previews stay visible
  /// while the current revision renders.
  final int? previewRevision;

  bool get previewCurrent => previewPath != null && previewRevision == revision;

  ScanPage edited(PageRecipe next, {bool? needsReview, bool? analyzed}) =>
      ScanPage(
        id: id,
        sourceId: sourceId,
        sourcePath: sourcePath,
        width: width,
        height: height,
        recipe: next,
        revision: revision + 1,
        needsReview: needsReview ?? this.needsReview,
        analyzed: analyzed ?? this.analyzed,
        previewPath: previewPath,
        previewRevision: previewRevision,
      );

  /// The user accepted the current edges without changing geometry.
  ScanPage reviewed() => ScanPage(
    id: id,
    sourceId: sourceId,
    sourcePath: sourcePath,
    width: width,
    height: height,
    recipe: recipe,
    revision: revision,
    analyzed: true,
    previewPath: previewPath,
    previewRevision: previewRevision,
  );

  ScanPage withPreview(String path, int renderedRevision) {
    if (renderedRevision != revision) return this;
    return ScanPage(
      id: id,
      sourceId: sourceId,
      sourcePath: sourcePath,
      width: width,
      height: height,
      recipe: recipe,
      revision: revision,
      needsReview: needsReview,
      analyzed: analyzed,
      previewPath: path,
      previewRevision: renderedRevision,
    );
  }

  /// Preview files are recreatable cache entries and are not persisted.
  Map<String, dynamic> toJson() => {
    'id': id,
    'sourceId': sourceId,
    'sourcePath': sourcePath,
    'width': width,
    'height': height,
    'recipe': recipe.toJson(),
    'revision': revision,
    'needsReview': needsReview,
    'analyzed': analyzed,
  };
}

final class ScanDocument {
  ScanDocument({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    Iterable<ScanPage> pages = const [],
    this.isDraft = true,
  }) : pages = List.unmodifiable(pages) {
    if (this.pages.length > maxDocumentPages ||
        this.pages.map((p) => p.id).toSet().length != this.pages.length) {
      throw ArgumentError('Invalid page collection.');
    }
  }
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ScanPage> pages;
  final bool isDraft;

  ScanDocument copyWith({
    String? title,
    Iterable<ScanPage>? pages,
    bool? isDraft,
    DateTime? updatedAt,
  }) => ScanDocument(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    pages: pages ?? this.pages,
    isDraft: isDraft ?? this.isDraft,
  );

  factory ScanDocument.fromJson(Map<String, dynamic> json) => ScanDocument(
    id: json['id'] as String,
    title: json['title'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    pages: (json['pages'] as List<dynamic>).map(
      (page) => ScanPage.fromJson(page as Map<String, dynamic>),
    ),
    isDraft: json['isDraft'] as bool,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'isDraft': isDraft,
    'pages': pages.map((page) => page.toJson()).toList(),
  };

  bool get isFull => pages.length >= maxDocumentPages;
  int indexOf(String pageId) => pages.indexWhere((p) => p.id == pageId);
  ScanPage? page(String pageId) {
    final index = indexOf(pageId);
    return index < 0 ? null : pages[index];
  }

  ScanDocument adding(Iterable<ScanPage> added, {int? at}) {
    final next = [...pages];
    next.insertAll(at ?? next.length, added);
    return copyWith(pages: next);
  }

  ScanDocument replacing(ScanPage page) {
    final index = indexOf(page.id);
    if (index < 0) return this;
    final next = [...pages]..[index] = page;
    return copyWith(pages: next);
  }

  ScanDocument removing(String pageId) =>
      copyWith(pages: pages.where((p) => p.id != pageId));

  ScanDocument reorder(int oldIndex, int newIndex) {
    RangeError.checkValidIndex(oldIndex, pages);
    RangeError.checkValueInInterval(newIndex, 0, pages.length);
    if (newIndex > oldIndex) newIndex--;
    final next = [...pages];
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    return copyWith(pages: next);
  }
}

final class ExportOptions {
  const ExportOptions({
    this.paper = PdfPaper.document,
    this.profile = PdfProfile.balanced,
    this.customQuality,
  });
  final PdfPaper paper;
  final PdfProfile profile;
  final int? customQuality;
  double get scale => switch (profile) {
    PdfProfile.compact => .5,
    PdfProfile.balanced => .75,
    PdfProfile.high => 1,
  };
  int get quality {
    if (customQuality case final value?) {
      if (value < 70 || value > 100) throw ArgumentError.value(value);
      return value;
    }
    return switch (profile) {
      PdfProfile.compact => 80,
      PdfProfile.balanced => 90,
      PdfProfile.high => 95,
    };
  }
}

/// Bounds the full render before allocating buffers; never upscales a source.
({int width, int height}) boundedSize(
  int width,
  int height, {
  int maxPixels = 24000000,
  int maxEdge = 32768,
  double scale = 1,
}) {
  if (width < 2 ||
      height < 2 ||
      maxPixels < 4 ||
      maxEdge < 2 ||
      !scale.isFinite ||
      scale <= 0 ||
      scale > 1) {
    throw ArgumentError('Invalid image dimensions.');
  }
  final factor = math.min(
    scale,
    math.min(
      math.sqrt(maxPixels / (width.toDouble() * height)),
      maxEdge / math.max(width, height),
    ),
  );
  var outputWidth = math.max(2, (width * factor).floor());
  var outputHeight = math.max(2, (height * factor).floor());
  if (outputWidth * outputHeight > maxPixels) {
    if (outputWidth >= outputHeight) {
      outputWidth = maxPixels ~/ outputHeight;
    } else {
      outputHeight = maxPixels ~/ outputWidth;
    }
  }
  return (width: outputWidth, height: outputHeight);
}

/// Placement of one image on a PDF page, in PostScript points.
final class PdfPlacement {
  const PdfPlacement({
    required this.pageWidth,
    required this.pageHeight,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });
  final double pageWidth;
  final double pageHeight;
  final double x;
  final double y;
  final double width;
  final double height;
}

const _pointsPerMillimetre = 72 / 25.4;

/// [width]/[height] are full-resolution rectified pixels. Document paper uses
/// 300 ppi nominal points; it does not infer physical paper size. A4 and
/// Letter fit proportionally inside 8 mm margins, matching image orientation.
PdfPlacement pdfPlacement(int width, int height, PdfPaper paper) {
  if (width < 1 || height < 1) {
    throw ArgumentError('Invalid image dimensions.');
  }
  if (paper == PdfPaper.document) {
    final w = width * 72 / 300, h = height * 72 / 300;
    return PdfPlacement(
      pageWidth: w,
      pageHeight: h,
      x: 0,
      y: 0,
      width: w,
      height: h,
    );
  }
  final (shortEdge, longEdge) = switch (paper) {
    PdfPaper.a4 => (210 * _pointsPerMillimetre, 297 * _pointsPerMillimetre),
    _ => (612.0, 792.0),
  };
  final landscape = width > height;
  final pageWidth = landscape ? longEdge : shortEdge;
  final pageHeight = landscape ? shortEdge : longEdge;
  const margin = 8 * _pointsPerMillimetre;
  final factor = math.min(
    (pageWidth - 2 * margin) / width,
    (pageHeight - 2 * margin) / height,
  );
  final w = width * factor, h = height * factor;
  return PdfPlacement(
    pageWidth: pageWidth,
    pageHeight: pageHeight,
    x: (pageWidth - w) / 2,
    y: (pageHeight - h) / 2,
    width: w,
    height: h,
  );
}
