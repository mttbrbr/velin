import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/camera_controller.dart';
import '../../application/document_controller.dart';
import '../../design_system/failure_text.dart';
import '../../design_system/quad_painter.dart';
import '../../l10n/app_localizations.dart';

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key});
  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final DocumentController _documents;
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 0,
  );

  @override
  void initState() {
    super.initState();
    _documents = ref.read(documentProvider.notifier);
    // Background page rendering competes with the live camera for memory
    // and CPU; it resumes when the camera closes.
    _documents.pauseProcessing(true);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(cameraProvider.notifier).setActive(true));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted) {
      unawaited(
        ref
            .read(cameraProvider.notifier)
            .setActive(state == AppLifecycleState.resumed),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flash.dispose();
    final documents = _documents;
    unawaited(Future.microtask(() => documents.pauseProcessing(false)));
    super.dispose();
  }

  Future<void> _capture(CameraController controller) async {
    unawaited(HapticFeedback.lightImpact());
    unawaited(_flash.forward(from: 1).then((_) => _flash.reverse()));
    await controller.takePicture();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final state = ref.watch(cameraProvider);
    final controller = ref.read(cameraProvider.notifier);
    final pages = ref.watch(documentProvider.select((s) => s.pages));
    final last = pages.lastOrNull;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(pages.isEmpty ? text.camera : text.pageCount(pages.length)),
        actions: [
          IconButton(
            tooltip: text.torch,
            onPressed: state.session == null || state.capturing
                ? null
                : controller.toggleTorch,
            icon: Icon(
              state.torch
                  ? Icons.flashlight_on_outlined
                  : Icons.flashlight_off_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: state.session == null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: state.opening
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    state.failure == null
                                        ? text.cameraUnavailable
                                        : failureText(text, state.failure!),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  const SizedBox(height: 24),
                                  FilledButton(
                                    onPressed: () => controller.setActive(true),
                                    child: Text(text.retry),
                                  ),
                                ],
                              ),
                      )
                    : AspectRatio(
                        aspectRatio:
                            state.session!.width / state.session!.height,
                        child: LayoutBuilder(
                          builder: (context, constraints) => GestureDetector(
                            onTapUp: (details) => controller.focus(
                              (details.localPosition.dx / constraints.maxWidth)
                                  .clamp(0, 1),
                              (details.localPosition.dy / constraints.maxHeight)
                                  .clamp(0, 1),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                RotatedBox(
                                  quarterTurns: state.session!.rotation ~/ 90,
                                  child: Texture(
                                    textureId: state.session!.textureId,
                                  ),
                                ),
                                if (state.detection case final found?)
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: QuadPainter(
                                        points: found.quad.corners
                                            .map((p) => Offset(p.x, p.y))
                                            .toList(),
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                IgnorePointer(
                                  child: FadeTransition(
                                    opacity: _flash,
                                    child: const ColoredBox(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                state.capturing
                    ? text.capturing
                    : state.detection == null
                    ? text.frameDocument
                    : text.documentFound,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: last == null
                          ? const SizedBox()
                          : Semantics(
                              label: text.pageCount(pages.length),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image(
                                      key: ValueKey(last.id),
                                      image: ResizeImage(
                                        FileImage(File(last.sourcePath)),
                                        width: 160,
                                        height: 160,
                                        policy: ResizeImagePolicy.fit,
                                      ),
                                      width: 48,
                                      height: 64,
                                      fit: BoxFit.cover,
                                      excludeFromSemantics: true,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox(width: 48, height: 64),
                                    ),
                                  ),
                                  Positioned(
                                    right: -8,
                                    top: -8,
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor: Colors.white,
                                      foregroundColor: Colors.black,
                                      child: Text(
                                        '${pages.length}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: text.capture,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(80, 80),
                    ),
                    onPressed: state.session == null || state.capturing
                        ? null
                        : () => _capture(controller),
                    icon: state.capturing
                        ? const SizedBox.square(
                            dimension: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.circle_outlined, size: 52),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: pages.isEmpty
                          ? const SizedBox()
                          : FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: state.capturing
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              child: Text(text.done),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
