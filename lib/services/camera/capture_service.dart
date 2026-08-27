import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';

import '../../core/errors/app_exceptions.dart';

/// Owns the [CameraController] lifecycle for FrameFlow's fully custom
/// capture UI (SRS FR-4.1 — no gallery write, no stock camera app).
///
/// `CameraController.takePicture()` writes the raw JPEG to an app-private
/// temp cache file as an unavoidable detail of the native capture
/// pipeline — it never touches the public gallery, so FR-4.1 holds, but
/// NFR 4.1's "RAM only, never disk" is technically brushed by this
/// transient file. [capturePhoto] reads the bytes into memory and deletes
/// that temp file synchronously in the same step, before compression or
/// encryption starts, so the exposure window is as short as possible.
class CaptureService {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  CameraLensDirection _currentLens = CameraLensDirection.back;

  CameraController get controller {
    final c = _controller;
    if (c == null) {
      throw const CaptureException(
        'CaptureService.initialize() was not called.',
      );
    }
    return c;
  }

  bool get isInitialized => _controller?.value.isInitialized ?? false;

  CameraLensDirection get currentLens => _currentLens;

  /// Whether there's a second lens to switch to (a device with only a
  /// back camera shouldn't show a switch button at all).
  bool get hasMultipleLenses =>
      _cameras.map((c) => c.lensDirection).toSet().length > 1;

  Future<void> initialize() async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw const CaptureException('No camera available on this device.');
    }
    await _start(_findLens(CameraLensDirection.back));
  }

  /// Toggles between front and back cameras — a no-op if the device only
  /// exposes one lens direction. If the new lens fails to open, falls
  /// back to reopening the previous one rather than leaving the screen
  /// with no working camera at all.
  Future<void> switchCamera() async {
    if (!hasMultipleLenses) return;
    final previousLens = _currentLens;
    final next = previousLens == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    try {
      await _start(_findLens(next));
    } catch (_) {
      await _start(_findLens(previousLens));
      rethrow;
    }
  }

  CameraDescription _findLens(CameraLensDirection direction) {
    return _cameras.firstWhere(
      (c) => c.lensDirection == direction,
      orElse: () => _cameras.first,
    );
  }

  /// Most Android devices only allow a single camera device open at a
  /// time — the old controller MUST be fully disposed before requesting
  /// the new one, or the new open request stalls/fails while the old one
  /// is still tearing down (this was the actual bug behind a blank
  /// preview after switching: the ordering used to be reversed).
  Future<void> _start(CameraDescription description) async {
    final old = _controller;
    _controller = null;
    await old?.dispose();

    final newController = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
    );
    await newController.initialize();
    _controller = newController;
    _currentLens = description.lensDirection;
  }

  Future<Uint8List> capturePhoto() async {
    final file = await controller.takePicture();
    final tempFile = File(file.path);
    try {
      return await tempFile.readAsBytes();
    } finally {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }

  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}
