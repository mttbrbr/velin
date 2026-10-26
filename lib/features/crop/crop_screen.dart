import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/document_controller.dart';
import '../../design_system/quad_painter.dart';
import '../../domain/scan.dart';
import '../../l10n/app_localizations.dart';

class CropScreen extends ConsumerStatefulWidget {
  const CropScreen({required this.pageId, super.key});
  final String pageId;
  @override
  ConsumerState<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends ConsumerState<CropScreen> {
  DocumentQuad? _quad;
  Offset? _finger;
  void _move(int corner, Point2 point) {
    final next = _quad!.replacing(corner, point);
    if (next != null) setState(() => _quad = next);
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final source = ref.watch(
      documentProvider.select((s) => s.document?.page(widget.pageId)),
    );
    final displaySize = source == null
        ? (width: 2, height: 2)
        : boundedSize(
            source.width,
            source.height,
            maxPixels: 2560000,
            maxEdge: 1600,
          );
    if (source == null) return const Scaffold();
    _quad ??= source.recipe.quad;
    final labels = [
      text.cornerTopLeft,
      text.cornerTopRight,
      text.cornerBottomRight,
      text.cornerBottomLeft,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(text.edges),
        actions: [
          TextButton(
            onPressed: () => setState(() => _quad = DocumentQuad.fullImage()),
            child: Text(text.reset),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = applyBoxFit(
                    BoxFit.contain,
                    Size(source.width.toDouble(), source.height.toDouble()),
                    Size(
                      (constraints.maxWidth - 48).clamp(2, double.infinity),
                      (constraints.maxHeight - 48).clamp(2, double.infinity),
                    ),
                  ).destination;
                  final maxLensLeft = (size.width - 32).clamp(
                    0.0,
                    double.infinity,
                  );
                  return Center(
                    child: SizedBox(
                      width: size.width + 48,
                      height: size.height + 48,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 24,
                            top: 24,
                            width: size.width,
                            height: size.height,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.file(
                                  File(source.sourcePath),
                                  cacheWidth: displaySize.width,
                                  cacheHeight: displaySize.height,
                                  fit: BoxFit.fill,
                                ),
                                IgnorePointer(
                                  child: CustomPaint(
                                    painter: QuadPainter(
                                      points: _quad!.corners
                                          .map((p) => Offset(p.x, p.y))
                                          .toList(),
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (var index = 0; index < 4; index++)
                            Positioned(
                              left: _quad!.corners[index].x * size.width,
                              top: _quad!.corners[index].y * size.height,
                              width: 48,
                              height: 48,
                              child: Semantics(
                                label: labels[index],
                                button: true,
                                customSemanticsActions: {
                                  CustomSemanticsAction(
                                    label: text.moveUp,
                                  ): () => _move(
                                    index,
                                    Point2(
                                      _quad!.corners[index].x,
                                      _quad!.corners[index].y - .001,
                                    ),
                                  ),
                                  CustomSemanticsAction(
                                    label: text.moveDown,
                                  ): () => _move(
                                    index,
                                    Point2(
                                      _quad!.corners[index].x,
                                      _quad!.corners[index].y + .001,
                                    ),
                                  ),
                                  CustomSemanticsAction(
                                    label: text.moveLeft,
                                  ): () => _move(
                                    index,
                                    Point2(
                                      _quad!.corners[index].x - .001,
                                      _quad!.corners[index].y,
                                    ),
                                  ),
                                  CustomSemanticsAction(
                                    label: text.moveRight,
                                  ): () => _move(
                                    index,
                                    Point2(
                                      _quad!.corners[index].x + .001,
                                      _quad!.corners[index].y,
                                    ),
                                  ),
                                },
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onPanStart: (_) => setState(
                                    () => _finger = Offset(
                                      _quad!.corners[index].x * size.width + 24,
                                      _quad!.corners[index].y * size.height +
                                          24,
                                    ),
                                  ),
                                  onPanUpdate: (details) {
                                    final p = _quad!.corners[index];
                                    _move(
                                      index,
                                      Point2(
                                        p.x + details.delta.dx / size.width,
                                        p.y + details.delta.dy / size.height,
                                      ),
                                    );
                                    setState(
                                      () => _finger = Offset(
                                        _quad!.corners[index].x * size.width +
                                            24,
                                        _quad!.corners[index].y * size.height +
                                            24,
                                      ),
                                    );
                                  },
                                  onPanEnd: (_) =>
                                      setState(() => _finger = null),
                                  onPanCancel: () =>
                                      setState(() => _finger = null),
                                  child: Center(
                                    child: Container(
                                      width: 16,
                                      height: 16,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.black,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (_finger case final finger?)
                            Positioned(
                              left: (finger.dx - 40).clamp(0, maxLensLeft),
                              top: -12,
                              child: RawMagnifier(
                                size: const Size(80, 80),
                                magnificationScale: 2,
                                focalPointOffset:
                                    finger -
                                    Offset(
                                      (finger.dx - 40).clamp(0, maxLensLeft) +
                                          40,
                                      28,
                                    ),
                                decoration: const MagnifierDecoration(
                                  shape: CircleBorder(
                                    side: BorderSide(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    ref
                        .read(documentProvider.notifier)
                        .setEdges(widget.pageId, _quad!);
                    Navigator.of(context).pop();
                  },
                  child: Text(text.apply),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
