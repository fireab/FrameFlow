import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/storage/repositories/settings_repository.dart';

void main() {
  late Directory tempDir;
  late Store store;
  late SettingsRepository repository;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('frameflow-test-settings');
    store = await openStore(directory: tempDir.path);
    repository = SettingsRepository(store);
  });

  tearDown(() {
    store.close();
    tempDir.deleteSync(recursive: true);
  });

  group('cameraTimerSeconds', () {
    test('defaults to off for a fresh settings row', () {
      expect(repository.getOrCreate().cameraTimerSeconds, 0);
    });

    test('remembers the last chosen delay', () async {
      final settings = repository.getOrCreate()..cameraTimerSeconds = 7;
      await repository.save(settings);
      expect(repository.getOrCreate().cameraTimerSeconds, 7);
    });

    test('an out-of-range stored value self-heals back to off', () async {
      final settings = repository.getOrCreate()..cameraTimerSeconds = 42;
      await repository.save(settings);
      expect(repository.getOrCreate().cameraTimerSeconds, 0);
    });
  });
}
