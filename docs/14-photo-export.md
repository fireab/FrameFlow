# Photo export (download to gallery)

Lets the user save an already-unlocked photo out of FrameFlow's encrypted
sandbox and into the phone's own Photos/gallery app — single-photo, or all
currently-unlocked photos in one action. Not in the original SRS; added on
request as a deliberate, user-initiated exception to "decrypted bytes never
touch disk" (see [`03-encryption.md`](03-encryption.md)'s "The one
deliberate exception" for why that's safe rather than a leak).

## `GalleryExportService`

`lib/services/export/gallery_export_service.dart` — a thin wrapper around
the `gal` package:

```dart
class GalleryExportService {
  Future<void> saveImage(Uint8List bytes, {required String filename}) {
    return Gal.putImageBytes(bytes, name: filename);
  }
}
```

`gal` was chosen over older alternatives (e.g. `image_gallery_saver`)
because it handles the Android/iOS gallery-write permission prompt
internally and targets modern scoped storage (`MediaStore` on Android, the
`Photos` framework's add-only access on iOS) without needing the broader,
deprecated `WRITE_EXTERNAL_STORAGE` permission. iOS needs
`NSPhotoLibraryAddUsageDescription` in `Info.plist` (present); Android needs
no manifest changes — `gal`'s own manifest merge covers it.

Registered as a lazy singleton in `service_locator.dart`, same as every
other service.

## Filenames

`photoExportFilename()` (`lib/core/utils/photo_filename.dart`) — a pure
function, `FrameFlow_yyyyMMdd_HHmmss`, built from the photo's `capturedAt`
(not the moment of export), so a batch of exports sorts and identifies by
the date they actually represent rather than all clustering around
whenever the export happened to run.

## Two entry points, one shared loader

Both entry points call `loadDecryptedPhotoBytes()`
(`lib/features/timeline/unlocked_photo_image.dart` — see
[`03-encryption.md`](03-encryption.md)), the same function
`UnlockedPhotoImage` uses to render a photo on-screen, sharing the same
in-memory decrypted-bytes cache. Exporting a photo you're already looking
at costs nothing extra; exporting one you haven't viewed yet decrypts it
once, on demand, same as viewing would.

### Single photo — `PhotoViewerScreen`

The full-screen swipeable viewer (opened by tapping an unlocked tile) has a
download icon in its header, replacing what was previously just balancing
whitespace next to the close button. Tapping it downloads whichever photo
is currently on-screen (`_index` in the `PageView`). Shows a spinner in
place of the icon while in flight, then a `SnackBar`:
`'Saved to Photos'` on success, or a specific message for
`GalException` (permission denied) vs. any other failure.

### All unlocked — `DownloadAllButton`

`lib/features/timeline/download_all_button.dart`, rendered above the
Gallery grid (`GalleryView`), only when there's at least one unlocked
photo. **Deliberately not a full multi-select mode** — no per-photo
checkboxes, no selection state — just one action that downloads everything
currently unlocked, on the reasoning that "back up my unlocked progress
photos externally" is the real use case, and a full selection UI would be
meaningfully more UI weight for very little extra value over "just get all
of them."

```dart
for (final photo in photos) {
  try {
    final bytes = await loadDecryptedPhotoBytes(photo);
    await exporter.saveImage(bytes, filename: photoExportFilename(photo.capturedAt));
    saved++;
  } on GalException {
    permissionDenied = true;
    break; // every subsequent attempt would fail the same way
  } catch (_) {
    // Skip this one, keep going — one bad photo shouldn't abort an
    // otherwise-successful batch.
  }
}
```

Two different failure-handling strategies in the same loop, deliberately:
a **permission** failure (`GalException`) is systemic — every remaining
photo would fail the exact same way, so it stops immediately rather than
burning through the rest of the batch for nothing. Any **other** failure
(e.g. one photo's Telegram fetch times out because it was never synced
locally) is treated as photo-specific — logged as a skip, and the loop
keeps going, so one bad photo doesn't sink an otherwise-successful export
of the other nineteen. The button shows live progress ("Downloading
3/12…") and a final summary SnackBar (`'Saved 12 photos to Photos'` or,
on partial failure, `'Saved 10 of 12 photos to Photos'`).

## What's still locked stays locked

Both entry points only ever operate on already-unlocked photos —
`PhotoViewerScreen`'s photo list is the unlocked-only subset passed in from
`GalleryView`, and `DownloadAllButton` receives `unlockedPhotos` the same
way. Neither has any code path that could reach a locked photo's bytes; the
underlying `loadDecryptedPhotoBytes()` has no special-casing for "export
anyway" that could bypass the lock — it's the exact same function, with the
exact same "only called for unlocked photos" invariant, that the on-screen
viewer already relies on.
