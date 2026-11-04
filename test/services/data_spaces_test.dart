import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/storage/data_spaces.dart';
import 'package:frameflow/services/storage/entities/settings_entity.dart';
import 'package:frameflow/services/storage/objectbox_store.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late DataSpaces spaces;

  setUp(() {
    root = Directory.systemTemp.createTempSync('frameflow-test-spaces');
    spaces = DataSpaces(root.path);
  });

  tearDown(() => root.deleteSync(recursive: true));

  Uint8List key(int seed) => Uint8List.fromList(List.filled(32, seed));

  group('keyFingerprint', () {
    test('is stable, 16 hex chars, and differs per key', () async {
      final a = await keyFingerprint(key(1));
      expect(a, matches(RegExp(r'^[0-9a-f]{16}$')));
      expect(await keyFingerprint(key(1)), a);
      expect(await keyFingerprint(key(2)), isNot(a));
    });
  });

  test('opens a space whose parent folders do not exist yet', () async {
    // Regression: the first launch with data spaces froze on the splash
    // because `frameflow-spaces/` didn't exist.
    final store = await ObjectBoxStore.openStoreAt(spaces.pendingDir);
    store.close();
    expect(Directory(spaces.pendingDir).existsSync(), isTrue);
  });

  test('a fresh phone has no stored data', () {
    expect(spaces.hasStoredData, isFalse);
    expect(spaces.hasSpace('abc'), isFalse);
  });

  test('the pending space alone does not count as stored data', () {
    Directory(spaces.pendingDir).createSync(recursive: true);
    expect(spaces.hasStoredData, isFalse);
  });

  test("a key's space counts as stored data", () {
    Directory(spaces.dirFor('abc')).createSync(recursive: true);
    expect(spaces.hasStoredData, isTrue);
    expect(spaces.hasSpace('abc'), isTrue);
    expect(spaces.hasSpace('def'), isFalse);
  });

  group('legacy database', () {
    Future<void> createLegacy({int? lastBackupMessageId}) async {
      final store = await openStore(directory: spaces.legacyDir);
      store.box<SettingsEntity>().put(
        SettingsEntity(lastBackupMessageId: lastBackupMessageId),
      );
      store.close();
    }

    test('counts as stored data and reports its last backup message', () async {
      await createLegacy(lastBackupMessageId: 41);
      expect(spaces.hasStoredData, isTrue);
      expect(await spaces.legacyLastBackupMessageId(), 41);
    });

    test('adoptLegacy moves it into the key\'s space', () async {
      await createLegacy(lastBackupMessageId: 41);
      await spaces.adoptLegacy('abc');

      expect(spaces.hasLegacy, isFalse);
      expect(spaces.hasSpace('abc'), isTrue);
      final store = await openStore(directory: spaces.dirFor('abc'));
      try {
        expect(
          store.box<SettingsEntity>().getAll().single.lastBackupMessageId,
          41,
        );
      } finally {
        store.close();
      }
    });

    test('adoptLegacy never overwrites an existing space', () async {
      await createLegacy();
      Directory(spaces.dirFor('abc')).createSync(recursive: true);
      File(p.join(spaces.dirFor('abc'), 'marker')).writeAsStringSync('x');

      await spaces.adoptLegacy('abc');

      expect(spaces.hasLegacy, isTrue);
      expect(File(p.join(spaces.dirFor('abc'), 'marker')).existsSync(), isTrue);
    });

    test('no legacy database → no last backup message', () async {
      expect(await spaces.legacyLastBackupMessageId(), isNull);
    });
  });
}
