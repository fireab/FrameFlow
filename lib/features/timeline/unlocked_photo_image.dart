import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/service_locator.dart';
import '../../core/errors/app_exceptions.dart';
import '../../core/theme/app_colors.dart';
import '../../services/crypto/crypto_service.dart';
import '../../services/crypto/encrypted_blob.dart';
import '../../services/crypto/secure_key_store.dart';
import '../../services/storage/entities/photo_entity.dart';
import '../../services/telegram/telegram_api.dart';

/// In-memory cache so scrolling the gallery / flipping through Compare or
/// Slideshow doesn't re-download-and-decrypt the same unlocked photo on
/// every rebuild — keyed by [PhotoEntity.id]. Cleared only when the app
/// process restarts; decrypted bytes never touch disk (NFR 4.1) — the one
/// deliberate exception being a user explicitly exporting to their
/// gallery (see `GalleryExportService`), which is choosing to leave the
/// encrypted sandbox on purpose, not a leak.
final Map<int, Uint8List> _decryptedPhotoCache = {};

/// Shared with the download actions (single-photo in `PhotoViewerScreen`,
/// "download all" in `GalleryView`) so exporting a photo that's already
/// being viewed doesn't re-download-and-decrypt it a second time. Only
/// ever called for unlocked photos — same invariant as the widget below.
Future<Uint8List> loadDecryptedPhotoBytes(PhotoEntity photo) async {
  final cached = _decryptedPhotoCache[photo.id];
  if (cached != null) return cached;

  final packed = await _readPackedBytes(photo);
  final blob = EncryptedBlob.fromBytes(packed);
  final plaintext = await getIt<CryptoService>().decrypt(blob);
  _decryptedPhotoCache[photo.id] = plaintext;
  return plaintext;
}

Future<Uint8List> _readPackedBytes(PhotoEntity photo) async {
  final localPath = photo.localPath;
  if (localPath != null) {
    return File(localPath).readAsBytes();
  }
  final fileId = photo.remoteFileId;
  if (fileId == null) {
    throw const CaptureException(
      'Photo has no local file and no remote reference yet.',
    );
  }
  final botToken = await getIt<SecureKeyStore>().readBotToken();
  if (botToken == null) {
    throw const CaptureException('Not connected to Telegram.');
  }
  final api = getIt<TelegramApi>();
  final url = await api.getFileDownloadUrl(botToken: botToken, fileId: fileId);
  return api.downloadFile(url);
}

/// Renders the real photo for an already-unlocked [PhotoEntity]: reads
/// the local `.bin` if it's still on-device, otherwise downloads it from
/// Telegram via [PhotoEntity.remoteFileId], decrypts it, and displays it.
/// Only ever called for unlocked photos — locked ones must never reach
/// this widget (SRS FR-6.2: block early fetch/decrypt entirely).
class UnlockedPhotoImage extends StatefulWidget {
  final PhotoEntity photo;
  final BoxFit fit;

  const UnlockedPhotoImage({
    super.key,
    required this.photo,
    this.fit = BoxFit.cover,
  });

  @override
  State<UnlockedPhotoImage> createState() => _UnlockedPhotoImageState();
}

class _UnlockedPhotoImageState extends State<UnlockedPhotoImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant UnlockedPhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.id != widget.photo.id) {
      // NOT `setState(() => _future = _load())` — that arrow-body's value
      // is `_load()`'s own Future, so the callback itself would return a
      // Future, which `setState` explicitly rejects at runtime.
      setState(() {
        _future = _load();
      });
    }
  }

  Future<Uint8List> _load() => loadDecryptedPhotoBytes(widget.photo);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const ColoredBox(
            color: AppColors.panel,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accent,
                ),
              ),
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const ColoredBox(
            color: AppColors.panel,
            child: Center(
              child: Icon(
                Icons.broken_image_outlined,
                color: AppColors.inkFainter,
              ),
            ),
          );
        }
        return Image.memory(
          snapshot.data!,
          fit: widget.fit,
          gaplessPlayback: true,
        );
      },
    );
  }
}
