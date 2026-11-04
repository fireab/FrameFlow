import 'dart:io';

import '../../objectbox.g.dart';
import '../crypto/secure_key_store.dart';
import 'data_spaces.dart';

/// Thin holder around the generated ObjectBox [Store]. Must be reopened
/// per isolate — the main-isolate instance created via [open] is NOT
/// usable from the `workmanager` background callback isolate, which calls
/// [open] again on its own fresh instance (ObjectBox allows multiple
/// `Store` handles onto the same file across isolates).
class ObjectBoxStore {
  final Store store;
  const ObjectBoxStore._(this.store);

  /// Opens the data space of the recovery key currently in secure storage
  /// (see [DataSpaces]), or the pending space when there's no key yet.
  ///
  /// [mayAdoptLegacy]: if this key has no space yet, move the
  /// pre-data-spaces database into it — right for a normal launch (that
  /// database is the current key's), wrong right after starting fresh
  /// with a brand-new key, which must begin empty.
  static Future<ObjectBoxStore> open({bool mayAdoptLegacy = true}) async {
    final spaces = await DataSpaces.forApp();
    final key = await SecureKeyStore().readAesKey();
    final String directory;
    if (key == null) {
      directory = spaces.pendingDir;
    } else {
      final fingerprint = await keyFingerprint(key);
      if (mayAdoptLegacy) await spaces.adoptLegacy(fingerprint);
      directory = spaces.dirFor(fingerprint);
    }
    return ObjectBoxStore._(await openStoreAt(directory));
  }

  /// Opens (creating if needed) the database in [directory]. ObjectBox
  /// creates only the last path segment, not missing parents — like
  /// `frameflow-spaces/` on a phone's first launch with data spaces.
  static Future<Store> openStoreAt(String directory) async {
    await Directory(directory).create(recursive: true);
    return openStore(directory: directory);
  }

  void close() => store.close();
}
