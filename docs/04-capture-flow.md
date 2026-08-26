# Capture flow

Everything from tapping the shutter to a photo being encrypted, on disk, and
queued for sync.

## 1. Camera screen — live preview

`lib/features/camera/camera_screen.dart`. `CaptureService`
(`lib/services/camera/capture_service.dart`) wraps the `camera` plugin's
`CameraController`. Two things worth knowing:

- **Aspect-ratio-correct preview**: the raw `CameraPreview` widget doesn't
  preserve the sensor's aspect ratio if just dropped into a `Stack(fit:
  StackFit.expand)` — it stretches. `_CameraPreviewCover` fixes this with
  `FittedBox(fit: BoxFit.cover)` over a `SizedBox` sized to the
  (portrait-swapped, since the sensor always reports landscape dimensions)
  preview size.
- **Camera switching**: `CaptureService.switchCamera()` disposes the *old*
  controller and awaits that completing before creating the new one. Most
  Android devices only allow one open camera device at a time — opening the
  new one before closing the old one causes the new camera to silently fail
  to open. There's a try/catch fallback that reopens the previous lens if
  the switch itself fails.

## 2. Shutter tap — availability check first

`_onShutterTap()` in `camera_screen.dart` calls
`checkCaptureAvailability()` (`lib/core/utils/capture_availability.dart`)
*before* touching the camera at all:

- Is today a scheduled photo day (`settings.photoWeekdays`)?
- Is today's capture count already at `settings.maxPhotosPerDay`?

If either check fails, the shutter still visually dims but stays tappable —
tapping it shows a `SnackBar` explaining why, rather than the tap silently
doing nothing. If it passes, `_captureService.capturePhoto()` grabs the raw
JPEG bytes from the camera.

## 3. Preview / confirm — nothing is saved yet

`CapturePreviewOverlay` (`lib/features/camera/capture_preview_overlay.dart`)
shows the just-captured photo full-screen with **Discard** and **Save**
buttons. This overlay is purely local `CameraScreen` widget state
(`_pendingBytes`) — no database write, no encryption, no compression has
happened at this point. The raw bytes exist only in memory.

- **Discard** → `_onDiscardTap()` just clears `_pendingBytes` and returns to
  the live preview. Nothing was ever persisted.
- **Save** → `_onSaveTap()` clears `_pendingBytes` and calls
  `AppNotifier.takePhoto(bytes)`, which is where the real pipeline starts.

## 4. `AppNotifier.takePhoto()` — busy/done UI state

Sets `CaptureState.busy` (shows `CaptureBusyOverlay`), calls
`CaptureFlowService.captureAndQueue(bytes)`, then sets `CaptureState.done`
(shows `CaptureDoneOverlay`) on success. On
`DailyPhotoLimitReachedException` or any other error, resets to
`CaptureState.idle` and shows a toast instead — this is a second,
belt-and-suspenders check against the daily limit (the first was the
pre-capture availability check in step 2; this one guards against a race
where the limit was hit by something else between the check and the save).

## 5. `CaptureFlowService.captureAndQueue()` — the real pipeline

`lib/services/capture/capture_flow_service.dart`, in order:

1. **Daily limit check** (again — see above) against
   `PhotoRepository.countCapturedOn(DateTime.now())`.
2. **Compress**: `ImageCompressor.compressUnderLimit()`
   (`lib/services/camera/image_compressor.dart`) tries quality steps
   `[85, 65, 45]` at `minWidth/minHeight: 2400`, stopping at the first
   result under the compressed-size ceiling (`AppConstants.compressedImageLimitBytes`,
   15MB). Throws `ImageTooLargeAfterCompressionException` if even quality 45
   doesn't get under the limit — this essentially never happens given the
   generous ceiling.
3. **Encrypt**: `CryptoService.encrypt(compressed)` → an `EncryptedBlob`.
   See [`03-encryption.md`](03-encryption.md).
4. **Write to disk**: `_writeBinFile()` packs the blob
   (`blob.toBytes()`) into `<app documents dir>/frameflow-photos/photo_<microsecondsSinceEpoch>.bin`.
5. **Compute the unlock date**: `UnlockRuleEngine.computeUnlockDate()` — see
   [`07-unlock-rules.md`](07-unlock-rules.md) for what each lock rule type
   produces here.
6. **Allocate a notification id**: `settings.nextNotificationId`, then
   incremented and persisted — see [`08-notifications.md`](08-notifications.md).
7. **Insert the `PhotoEntity`** with everything computed above, including the
   frozen `lockRuleTypeSnapshot`/`milestoneThresholdSnapshot`/`workoutCountAtCapture`
   snapshots (see [`02-data-model.md`](02-data-model.md) for why these are
   frozen rather than live-computed).
8. **Enqueue for sync**: `enqueueForSync(id)` — a closure wired to
   `SyncQueue.enqueue` at composition time. See [`05-sync.md`](05-sync.md)
   for what happens from here.

At this point `captureAndQueue()` returns and `AppNotifier` flips to
`CaptureState.done`. The photo is fully encrypted on disk and queued; sync
happens independently from here on.
