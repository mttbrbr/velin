import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/contracts.dart';
import 'dependencies.dart';
import 'document_controller.dart';

final cameraProvider =
    NotifierProvider.autoDispose<CameraController, CameraViewState>(
      CameraController.new,
    );

final class CameraViewState {
  const CameraViewState({
    this.session,
    this.detection,
    this.failure,
    this.opening = false,
    this.capturing = false,
    this.torch = false,
  });
  final CameraSession? session;
  final Detection? detection;
  final ScanFailure? failure;
  final bool opening;
  final bool capturing;
  final bool torch;
}

class CameraController extends Notifier<CameraViewState> {
  bool _desired = false;
  bool _disposed = false;
  bool _polling = false;
  Future<void>? _transition;
  Timer? _timer;
  CameraGateway get camera => ref.read(scannerDependenciesProvider).camera;

  @override
  CameraViewState build() {
    final gateway = camera;
    ref.onDispose(() {
      _disposed = true;
      _desired = false;
      _timer?.cancel();
      unawaited(gateway.close().catchError((Object _) {}));
    });
    return const CameraViewState();
  }

  Future<void> setActive(bool active) {
    _desired = active;
    return _transition ??= _reconcile().whenComplete(() => _transition = null);
  }

  Future<void> _reconcile() async {
    final gateway = camera;
    while (!_disposed && _desired != (state.session != null)) {
      if (_desired) {
        state = const CameraViewState(opening: true);
        try {
          final session = await gateway.open();
          if (_disposed) {
            await gateway.close();
            return;
          }
          state = CameraViewState(session: session);
          _timer?.cancel();
          _timer = Timer.periodic(
            const Duration(milliseconds: 125),
            (_) => _poll(),
          );
        } on ScanFailure catch (error) {
          if (!_disposed) state = CameraViewState(failure: error);
          _desired = false;
        }
      } else {
        _timer?.cancel();
        try {
          await gateway.close();
        } on ScanFailure catch (error) {
          if (!_disposed) state = CameraViewState(failure: error);
          return;
        }
        if (!_disposed) state = const CameraViewState();
      }
    }
  }

  Future<void> _poll() async {
    final session = state.session;
    if (_polling || session == null || state.capturing) return;
    _polling = true;
    try {
      final found = await camera.latestDetection();
      if (!_disposed &&
          !state.capturing &&
          state.session?.sessionId == session.sessionId) {
        state = CameraViewState(
          session: session,
          detection: found,
          torch: state.torch,
        );
      }
    } on ScanFailure catch (error) {
      if (!_disposed &&
          !state.capturing &&
          state.session?.sessionId == session.sessionId) {
        state = CameraViewState(
          session: session,
          failure: error,
          torch: state.torch,
        );
      }
    } finally {
      _polling = false;
    }
  }

  Future<void> focus(double x, double y) async {
    try {
      await camera.focus(x, y);
    } on ScanFailure catch (error) {
      _report(error);
    }
  }

  Future<void> toggleTorch() async {
    final enabled = !state.torch;
    try {
      await camera.setTorch(enabled);
      if (!_disposed) {
        state = CameraViewState(
          session: state.session,
          detection: state.detection,
          torch: enabled,
          capturing: state.capturing,
        );
      }
    } on ScanFailure catch (error) {
      _report(error);
    }
  }

  void _report(ScanFailure error) {
    if (!_disposed) {
      state = CameraViewState(
        session: state.session,
        detection: state.detection,
        failure: error,
        torch: state.torch,
        capturing: state.capturing,
      );
    }
  }

  /// Captures one page and keeps the session open for the next one.
  /// Returns true once the page is durably part of the document.
  Future<bool> takePicture() async {
    final session = state.session;
    if (session == null || state.capturing) return false;
    final documents = ref.read(documentProvider.notifier);
    if (ref.read(documentProvider).remaining <= 0) {
      _report(const ScanFailure(FailureCode.pageLimit));
      return false;
    }
    state = CameraViewState(
      session: session,
      detection: state.detection,
      torch: state.torch,
      capturing: true,
    );
    var added = false;
    try {
      final destination = await ref
          .read(scannerDependenciesProvider)
          .store
          .allocateOriginal();
      final source = await camera.capture(destination);
      if (_disposed) return false;
      added = await documents.addSource(source);
    } on ScanFailure catch (error) {
      if (!_disposed) {
        state = CameraViewState(
          session: state.session,
          failure: error,
          torch: state.torch,
        );
      }
      return false;
    }
    if (!_disposed) {
      state = CameraViewState(
        session: state.session,
        detection: state.detection,
        torch: state.torch,
      );
    }
    return added;
  }
}
