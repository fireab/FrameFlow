import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../objectbox.g.dart';
import 'entities/settings_entity.dart';

/// Short, one-way fingerprint of an AES key (first 8 bytes of its SHA-256,
/// as hex). Names a key's data space on disk without revealing the key.
Future<String> keyFingerprint(Uint8List keyBytes) async {
  final hash = await Sha256().hash(keyBytes);
  return hash.bytes
      .take(8)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
}

/// Each recovery key owns its own ObjectBox database ("data space") under
/// `frameflow-spaces/<fingerprint>/`, so starting fresh never mixes with —
/// or deletes — another key's Flows, photos, workouts or weight, and
/// entering an old recovery code on this phone reopens that key's data
/// exactly where it was left.
///
/// - `_pending/` is used while no key exists yet (mid-onboarding, or after
///   a disconnect).
/// - `frameflow-db/` is where everything lived before data spaces; it is
///   moved into the current key's space the first time that key opens.
class DataSpaces {
  final String rootDir;

  const DataSpaces(this.rootDir);

  static Future<DataSpaces> forApp() async =>
      DataSpaces((await getApplicationDocumentsDirectory()).path);

  static const String _spacesFolder = 'frameflow-spaces';
  static const String _pendingFolder = '_pending';
  static const String _legacyFolder = 'frameflow-db';

  String get _spacesDir => p.join(rootDir, _spacesFolder);
  String get legacyDir => p.join(rootDir, _legacyFolder);
  String get pendingDir => p.join(_spacesDir, _pendingFolder);
  String dirFor(String fingerprint) => p.join(_spacesDir, fingerprint);

  bool hasSpace(String fingerprint) =>
      Directory(dirFor(fingerprint)).existsSync();

  bool get hasLegacy => Directory(legacyDir).existsSync();

  /// Any data from a previous setup on this phone — a key's space or the
  /// pre-data-spaces database — that a recovery code could reopen.
  bool get hasStoredData {
    if (hasLegacy) return true;
    final spaces = Directory(_spacesDir);
    if (!spaces.existsSync()) return false;
    return spaces.listSync().whereType<Directory>().any(
      (d) => p.basename(d.path) != _pendingFolder,
    );
  }

  /// Moves the pre-data-spaces database into [fingerprint]'s space.
  /// No-op if there's nothing to move or the space already exists.
  Future<void> adoptLegacy(String fingerprint) async {
    if (!hasLegacy || hasSpace(fingerprint)) return;
    await Directory(_spacesDir).create(recursive: true);
    await Directory(legacyDir).rename(dirFor(fingerprint));
  }

  /// `lastBackupMessageId` recorded in the pre-data-spaces database, or
  /// null. Used to tell whether that database belongs to a recovery code:
  /// if its last backup is the very message the code just decrypted, it's
  /// the same setup.
  Future<int?> legacyLastBackupMessageId() async {
    if (!hasLegacy) return null;
    final store = await openStore(directory: legacyDir);
    try {
      return store
          .box<SettingsEntity>()
          .getAll()
          .firstOrNull
          ?.lastBackupMessageId;
    } finally {
      store.close();
    }
  }
}
