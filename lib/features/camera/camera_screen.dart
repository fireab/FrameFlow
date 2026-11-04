import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/capture_availability.dart';
import '../../core/widgets/primary_button.dart';
import '../../services/camera/capture_service.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import '../flows/flow_setup_screens.dart';
import 'capture_busy_overlay.dart';
import 'capture_done_overlay.dart';
import 'capture_preview_overlay.dart';
import 'countdown_overlay.dart';
import 'timer_picker_strip.dart';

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

  /// Seconds left on the self-timer, or null when no countdown is running.
  int? _countdownRemaining;
  Timer? _countdownTimer;
  bool _timerPickerOpen = false;

  @override
  void initState() {
    super.initState();
    _initFuture = _captureService.initialize();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _captureService.dispose();
    super.dispose();
  }

  Future<void> _onShutterTap() async {
    // A second tap mid-countdown cancels it, like a phone's own camera.
    if (_countdownRemaining != null) {
      _cancelCountdown();
      return;
    }
    if (ref.read(appNotifierProvider).captureState != CaptureState.idle) return;
    if (_pendingBytes != null) return;

    final settings = ref.read(settingsProvider).valueOrNull;
    final photos = ref.read(photosProvider).valueOrNull;
    if (settings == null ||
        photos == null ||
        !ref.read(flowsProvider).hasValue) {
      return; // still loading — ignore the tap rather than guess
    }

    final availability = checkCaptureAvailability(
      flow: ref.read(currentFlowProvider),
      allPhotos: photos,
    );
    if (!availability.canCapture) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(availability.blockedReason!)));
      return;
    }

    // Availability is checked before the countdown, not after it, so the
    // user never waits out a timer only to be told they can't capture.
    final timerSeconds = settings.cameraTimerSeconds;
    if (timerSeconds > 0) {
      _startCountdown(timerSeconds);
    } else {
      await _capture();
    }
  }

  void _startCountdown(int seconds) {
    setState(() {
      _timerPickerOpen = false;
      _countdownRemaining = seconds;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = (_countdownRemaining ?? 1) - 1;
      if (remaining > 0) {
        setState(() => _countdownRemaining = remaining);
        return;
      }
      timer.cancel();
      _countdownTimer = null;
      setState(() => _countdownRemaining = null);
      _capture();
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (mounted && _countdownRemaining != null) {
      setState(() => _countdownRemaining = null);
    }
  }

  Future<void> _capture() async {
    if (_pendingBytes != null || _switchingCamera) return;
    final bytes = await _captureService.capturePhoto();
    if (mounted) setState(() => _pendingBytes = bytes);
  }

  void _onTimerButtonTap() {
    if (_countdownRemaining != null) return;
    setState(() => _timerPickerOpen = !_timerPickerOpen);
  }

  void _onTimerSelected(int seconds) {
    setState(() => _timerPickerOpen = false);
    ref.read(appNotifierProvider.notifier).setCameraTimerSeconds(seconds);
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
    _cancelCountdown();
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
    final flowsLoaded = ref.watch(flowsProvider).hasValue;
    final currentFlow = ref.watch(currentFlowProvider);
    final availability = (!flowsLoaded || photosAsync.valueOrNull == null)
        ? null
        : checkCaptureAvailability(
            flow: currentFlow,
            allPhotos: photosAsync.valueOrNull!,
          );
    final shutterDimmed =
        captureState != CaptureState.idle || availability?.canCapture == false;
    final timerSeconds = settingsAsync.valueOrNull?.cameraTimerSeconds ?? 0;
    final countingDown = _countdownRemaining != null;

    // `MainShell` keeps this screen alive in an IndexedStack, so leaving
    // the Camera tab doesn't dispose it — cancel any countdown explicitly
    // rather than letting it fire a capture behind another tab.
    ref.listen(appNotifierProvider.select((s) => s.tab), (_, tab) {
      if (tab != MainTab.camera) {
        _cancelCountdown();
        if (_timerPickerOpen) setState(() => _timerPickerOpen = false);
      }
    });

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
                      Positioned(
                        top: 16,
                        left: 16,
                        right: 76,
                        child: SafeArea(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _TimerButton(
                                seconds: timerSeconds,
                                active: _timerPickerOpen,
                                onTap: _onTimerButtonTap,
                              ),
                              if (_timerPickerOpen) ...[
                                const SizedBox(height: 10),
                                TimerPickerStrip(
                                  selectedSeconds: timerSeconds,
                                  onSelect: _onTimerSelected,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (countingDown)
                        CountdownOverlay(
                          secondsRemaining: _countdownRemaining!,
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
            // No Flow to take photos for — offer to start one instead of a
            // shutter that could only ever say no.
            if (flowsLoaded && currentFlow == null)
              Container(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 26),
                color: AppColors.background,
                child: PrimaryButton(
                  label: 'Start a new Flow',
                  onPressed: () => CreateFlowScreen.open(context),
                ),
              )
            else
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
                      // Shrinks to a rounded square while counting down — the
                      // usual "tap to stop" cue.
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: countingDown ? 28 : 56,
                        height: countingDown ? 28 : 56,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(
                            countingDown ? 6 : 28,
                          ),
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

/// Top-left preview control: a plain timer icon when the self-timer is off,
/// or the chosen delay (e.g. "5s") when it's on.
class _TimerButton extends StatelessWidget {
  final int seconds;
  final bool active;
  final VoidCallback onTap;

  const _TimerButton({
    required this.seconds,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: active
              ? AppColors.accent
              : AppColors.ink.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: seconds == 0
            ? const Icon(Icons.timer_outlined, color: Colors.white, size: 22)
            : Text(
                '${seconds}s',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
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
