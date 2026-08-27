# Encryption

## Primitives

- **AES-256-GCM**, via the `cryptography` package's `AesGcm.with256bits()`.
- **Hardware-accelerated** via `cryptography_flutter`'s native backend
  (Android Keystore/BoringSSL, iOS CryptoKit) — required to reliably hit the
  sub-100ms budget for a 2–5MB photo. The pure-Dart fallback path isn't fast
  enough to guarantee that on lower-end devices.
- **One key for the whole install**: a single AES-256 key, generated once
  during onboarding, used for every photo `.bin` file and the backup blob.
  There is no per-photo key.

## Where the key lives

`lib/services/crypto/secure_key_store.dart` — `SecureKeyStore` wraps
`flutter_secure_storage` (Keychain on iOS, Keystore-backed EncryptedSharedPreferences
on Android) and is the **only** place the bot token, chat id, and AES key
may live. They are never written to `SettingsEntity`, never included in any
backup payload, never logged.

```dart
Future<void> saveAesKey(Uint8List keyBytes) =>
    _storage.write(key: _aesKeyKey, value: base64Encode(keyBytes));
```

The key is generated once (`CryptoService.generateKey()`), shown to the user
exactly once during onboarding as a base64 "Recovery Code," then saved here.
`SecureKeyStore.readAesKeyAsRecoveryCode()` exists only to redisplay that
same value if ever needed — it's not a separate secret.

## The on-disk / on-wire format: `EncryptedBlob`

`lib/services/crypto/encrypted_blob.dart` packs an AES-GCM `SecretBox`
(ciphertext + nonce + authentication tag) into one self-describing binary
blob, used for **every** `.bin` file and for the encrypted backup upload:

```
offset  size   field
0       4      magic "FFB1" (ASCII)
4       1      format version (uint8)
5       1      nonce length N (uint8)
6       N      nonce bytes
6+N     2      mac length M (uint16, little-endian)
8+N     M      mac (authentication tag) bytes
8+N+M   ...    ciphertext (remaining bytes)
```

Explicit length-prefixed fields mean decryption never has to guess where
boundaries fall, even if a future format version changes the nonce or tag
size. `EncryptedBlob.fromBytes()` validates the magic and version before
attempting to read anything else, so a corrupted or foreign file fails fast
with a clear `FormatException` rather than a confusing crypto error.

## When encryption happens (exactly two call sites)

1. **Per photo, at capture** — `CaptureFlowService.captureAndQueue()`
   (`lib/services/capture/capture_flow_service.dart`) compresses the raw
   camera bytes, then calls `CryptoService.encrypt(compressed)` before
   anything is written to disk. The resulting `EncryptedBlob.toBytes()` *is*
   the `.bin` file — there's never a plaintext file on disk, not even
   momentarily.
2. **Per backup snapshot, after a successful sync batch** —
   `BackupService.runBackupIfDue()` serializes settings + photo metadata +
   workout logs to JSON, encrypts the whole JSON blob with the same key, and
   uploads it. See [`06-backup-restore.md`](06-backup-restore.md).

## When decryption happens (exactly two call sites)

1. **Per photo, on demand when actually viewed** —
   `loadDecryptedPhotoBytes()` (`lib/features/timeline/unlocked_photo_image.dart`),
   called both by `UnlockedPhotoImage` (the widget that renders a photo)
   and by the gallery-export actions (see
   [`14-photo-export.md`](14-photo-export.md)) so exporting a photo that's
   already on-screen doesn't decrypt it twice. Only ever invoked for a
   photo that's already unlocked; a locked photo's bytes are never fetched
   or decrypted at all (this is the actual enforcement mechanism behind
   "locked photos can't be peeked at" — not a UI-only blur). Decrypted
   bytes are cached in an in-memory `Map<int, Uint8List>` keyed by photo id
   so re-viewing (or exporting) the same photo doesn't re-decrypt it, but
   that cache has **no eviction** — it grows for the life of the app
   process. Fine at normal usage scale; would need a size cap if it ever
   mattered at much larger scale.
2. **Once, for the whole backup blob, during restore** —
   `BackupService.restoreFromPinnedBackup()` calls
   `CryptoService.decryptWithExplicitKey(downloadedBytes, recoveryCodeKeyBytes)`.
   This is the one place decryption uses a key that *isn't* already in
   secure storage — the user just typed it in as the Recovery Code, and it's
   only persisted to `SecureKeyStore` *after* decryption succeeds (see
   below).

## The one deliberate exception: exporting to your gallery

Everywhere else, decrypted bytes stay in memory only — never written to
disk unencrypted. Choosing to download an unlocked photo to the device's
own gallery (see [`14-photo-export.md`](14-photo-export.md)) is the single
exception, and it's deliberate: the user already has full plaintext access
to that specific photo on-screen at the moment they tap download, so
handing a copy to their own gallery isn't a new exposure — it's the user
choosing to take a copy outside FrameFlow's encrypted sandbox on purpose.
Nothing about the encryption/lock model changes for it: the export path
reuses the exact same `loadDecryptedPhotoBytes()` used for on-screen
viewing, and locked photos are just as unreachable to it as to anything
else.

## How a wrong Recovery Code is detected

There's no separate validation step. GCM authentication is inherent to the
decrypt call:

```dart
try {
  final plain = await _algorithm.decrypt(blob.toSecretBox(), secretKey: secretKey);
  return Uint8List.fromList(plain);
} on SecretBoxAuthenticationError {
  throw const WrongRecoveryCodeException();
}
```

A wrong key makes the GCM tag fail to verify, which throws
`SecretBoxAuthenticationError` — caught and re-thrown as
`WrongRecoveryCodeException`, which the restore UI displays as "That code
didn't work." This is also why `restoreFromPinnedBackup()` only calls
`_keyStore.saveBotToken/saveChatId/saveAesKey` *after* decryption succeeds —
never persist a recovery code that hasn't been proven to actually work.

## Performance characteristics

- **Decryption itself is cheap**: hardware-accelerated AES-GCM on a few-MB
  file is comfortably sub-100ms, negligible CPU/battery impact. It's not a
  perceptible "processing" step distinct from image loading.
- **The real memory cost is downstream of decryption, not decryption
  itself**: once you have decrypted JPEG bytes, `Image.memory()` decodes
  them into an uncompressed bitmap for rendering (a 4000×3000 photo decodes
  to roughly 48MB raw) — this cost is identical for *any* app displaying
  photos, encrypted or not. Flutter's own image cache manages this layer
  with automatic LRU eviction. It's a separate cache from FrameFlow's own
  decrypted-bytes cache described above.

## What's deliberately never encrypted

`SettingsBackupItem` and `WorkoutLogBackupItem` (the non-secret parts of the
backup payload) are plain data classes — encryption is applied once, to the
whole serialized `BackupPayload` JSON blob, not per-field. The three secrets
(token, chat id, AES key) are structurally excluded from the payload
entirely — see `BackupPayload`'s doc comment in
`lib/services/backup/backup_models.dart`.
