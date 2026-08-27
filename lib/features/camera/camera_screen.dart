import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/capture_availability.dart';
import '../../services/camera/capture_service.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import 'capture_busy_overlay.dart';
import 'capture_done_overlay.dart';
import 'capture_preview_overlay.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  final CaptureService _captureService = CaptureService();
  Future<void>? _initFuture;
  bool _switchingCamera = false;
  Uint8List? _pendingBytes;

  @override
  void initState() {
    super.initState();
    _initFuture = _captureService.initialize();
  }

  @override
  void dispose() {
    _captureService.dispose();
    super.dispose();
  }

  Future<void> _onShutterTap() async {
    if (ref.read(appNotifierProvider).captureState != CaptureState.idle) return;
    if (_pendingBytes != null) return;

    final settings = ref.read(settingsProvider).valueOrNull;
    final photos = ref.read(photosProvider).valueOrNull;
    if (settings == null || photos == null) {
      return; // still loading — ignore the tap rather than guess
    }

    final availability = checkCaptureAvailability(
      settings: settings,
      allPhotos: photos,
    );
    if (!availability.canCapture) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(availability.blockedReason!)));
      return;
    }

    final bytes = await _captureService.capturePhoto();
    if (mounted) setState(() => _pendingBytes = bytes);
  }

  void _onDiscardTap() => setState(() => _pendingBytes = null);

  Future<void> _onSaveTap() async {
    final bytes = _pendingBytes;
    if (bytes == null) return;
    setState(() => _pendingBytes = null);
    await ref.read(appNotifierProvider.notifier).takePhoto(bytes);
  }

  Future<void> _onSwitchCameraTap() async {
    if (_switchingCamera) return;
    setState(() => _switchingCamera = true);
    try {
      await _captureService.switchCamera();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't switch cameras — try again.")),
        );
      }
    } finally {
      if (mounted) setState(() => _switchingCamera = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final captureState = ref.watch(
      appNotifierProvider.select((s) => s.captureState),
    );
    final notifier = ref.read(appNotifierProvider.notifier);
    final settingsAsync = ref.watch(settingsProvider);
    final photosAsync = ref.watch(photosProvider);
    final availability =
        (settingsAsync.valueOrNull == null || photosAsync.valueOrNull == null)
        ? null
        : checkCaptureAvailability(
            settings: settingsAsync.valueOrNull!,
            allPhotos: photosAsync.valueOrNull!,
          );
    final shutterDimmed =
        captureState != CaptureState.idle || availability?.canCapture == false;

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: FutureBuilder<void>(
                future: _initFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done ||
                      !_captureService.isInitialized) {
                    return Container(
                      color: AppColors.ink,
                      alignment: Alignment.center,
                      child: const Text(
                        'camera preview\n(device camera access)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: Colors.white70,
                          height: 1.6,
                        ),
                      ),
                    );
                  }
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      _CameraPreviewCover(
                        controller: _captureService.controller,
                      ),
                      if (_captureService.hasMultipleLenses)
                        Positioned(
                          top: 16,
                          right: 16,
                          child: SafeArea(
                            child: GestureDetector(
                              onTap: _onSwitchCameraTap,
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.ink.withValues(alpha: 0.45),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: _switchingCamera
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.cameraswitch,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 26),
              color: AppColors.background,
              alignment: Alignment.center,
              child: Opacity(
                opacity: shutterDimmed ? 0.5 : 1,
                child: GestureDetector(
                  // Always tappable, even while dimmed — `_onShutterTap`
                  // shows a message explaining why when blocked, rather
                  // than the tap just silently doing nothing.
                  onTap: _onShutterTap,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.accent, width: 4),
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_pendingBytes != null)
          Positioned.fill(
            child: CapturePreviewOverlay(
              bytes: _pendingBytes!,
              onDiscard: _onDiscardTap,
              onSave: _onSaveTap,
            ),
          ),
        if (captureState == CaptureState.busy)
          const Positioned.fill(child: CaptureBusyOverlay()),
        if (captureState == CaptureState.done)
          Positioned.fill(
            child: CaptureDoneOverlay(
              onBackToTimeline: notifier.backToTimeline,
            ),
          ),
      ],
    );
  }
}

/// `CameraPreview` on its own doesn't preserve the sensor's aspect ratio —
/// stretched to fill whatever rect its parent gives it (which is exactly
/// what the plain `CameraPreview(controller)` used here previously did,
/// producing the distorted "wider/zoomed" look). This scales it uniformly
/// to fill the available space instead, cropping any excess rather than
/// stretching (matching how most camera apps fill a full-bleed preview).
class _CameraPreviewCover extends StatelessWidget {
  final CameraController controller;

  const _CameraPreviewCover({required this.controller});

  @override
  Widget build(BuildContext context) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) return CameraPreview(controller);

    // The camera sensor always reports its size in landscape terms
    // (width > height) regardless of the device's current orientation, so
    // displaying it correctly here means swapping width/height first.
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final displaySize = isLandscape
        ? previewSize
        : Size(previewSize.height, previewSize.width);

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: displaySize.width,
          height: displaySize.height,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}
