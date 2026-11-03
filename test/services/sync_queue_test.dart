import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:frameflow/objectbox.g.dart';
import 'package:frameflow/services/crypto/secure_key_store.dart';
import 'package:frameflow/services/storage/entities/photo_entity.dart';
import 'package:frameflow/services/storage/repositories/photo_repository.dart';
import 'package:frameflow/services/sync/sync_queue.dart';
import 'package:frameflow/services/telegram/telegram_api.dart';
import 'package:frameflow/services/telegram/telegram_client.dart';
import 'package:frameflow/services/telegram/telegram_models.dart';

/// Returns a fixed token/chat id so `SyncQueue` treats the app as onboarded
/// without touching the platform Keychain/Keystore.
class _FakeKeyStore extends SecureKeyStore {
  @override
  Future<String?> readBotToken() async => 'test-token';

  @override
  Future<int?> readChatId() async => 42;
}

/// `sendDocument` blocks until the test completes [gate], so the test
/// controls exactly when each upload finishes (or fails).
class _GatedTelegramApi extends TelegramApi {
  final Completer<void> gate = Completer<void>();
  final bool fail;
  int sendCount = 0;

  _GatedTelegramApi({this.fail = false}) : super(TelegramClient());

  @override
  Future<TelegramFileRef> sendDocument({
    required String botToken,
    required int chatId,
    required Uint8List bytes,
    required String filename,
    String? caption,
  }) async {
    sendCount++;
    await gate.future;
    if (fail) throw const SocketException('simulated network failure');
    return TelegramFileRef(
      fileId: 'file-$sendCount',
      fileUniqueId: 'unique-$sendCount',
      messageId: 100 + sendCount,
    );
  }
}

void main() {
  late Directory tempDir;
  late Store store;
  late PhotoRepository photoRepository;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('frameflow-test-sync');
    store = await openStore(directory: p.join(tempDir.path, 'db'));
    photoRepository = PhotoRepository(store);
  });

  tearDown(() {
    store.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<int> insertPendingPhoto() async {
    final bin = File(p.join(tempDir.path, 'photo.bin'))
      ..writeAsBytesSync([1, 2, 3]);
    return photoRepository.insert(
      PhotoEntity(
        localPath: bin.path,
        capturedAt: DateTime(2026, 1, 1),
        workoutCountAtCapture: 0,
        lockRuleTypeSnapshot: 'fixedDuration',
        notificationId: 10001,
      ),
    );
  }

  test(
    'overlapping triggers in one isolate upload the photo only once',
    () async {
      final id = await insertPendingPhoto();
      final api = _GatedTelegramApi();
      final queue = SyncQueue(
        telegramApi: api,
        keyStore: _FakeKeyStore(),
        photoRepository: photoRepository,
      );

      final first = queue.processPendingUploads();
      final second = queue.processPendingUploads();
      api.gate.complete();
      final results = await Future.wait([first, second]);

      expect(api.sendCount, 1);
      expect(results[0].succeeded, 1);
      expect(results[1].succeeded, 0);
      final photo = photoRepository.getById(id)!;
      expect(photo.isUploaded, isTrue);
      expect(photo.remoteFileId, 'file-1');
    },
  );

  test('a failed attempt never overwrites an upload another isolate finished '
      'meanwhile', () async {
    final id = await insertPendingPhoto();
    // Two separate queues stand in for the UI isolate and the workmanager
    // isolate — each has its own in-flight guard, sharing only the DB.
    final succeedingApi = _GatedTelegramApi();
    final failingApi = _GatedTelegramApi(fail: true);
    final uiQueue = SyncQueue(
      telegramApi: succeedingApi,
      keyStore: _FakeKeyStore(),
      photoRepository: photoRepository,
    );
    final backgroundQueue = SyncQueue(
      telegramApi: failingApi,
      keyStore: _FakeKeyStore(),
      photoRepository: photoRepository,
    );

    final uiRun = uiQueue.processPendingUploads();
    final backgroundRun = backgroundQueue.processPendingUploads();
    // Let both reach sendDocument before either finishes.
    await pumpEventQueue();
    expect(succeedingApi.sendCount, 1);
    expect(failingApi.sendCount, 1);

    succeedingApi.gate.complete();
    await uiRun;
    failingApi.gate.complete();
    final backgroundResult = await backgroundRun;

    expect(backgroundResult.failed, 0);
    final photo = photoRepository.getById(id)!;
    expect(photo.isUploaded, isTrue);
    expect(photo.remoteFileId, 'file-1');
    expect(photo.localPath, isNull);
    expect(photo.uploadAttempts, 0);
    expect(photo.lastError, isNull);
  });

  test('a genuine failure is still recorded for backoff', () async {
    final id = await insertPendingPhoto();
    final api = _GatedTelegramApi(fail: true)..gate.complete();
    final queue = SyncQueue(
      telegramApi: api,
      keyStore: _FakeKeyStore(),
      photoRepository: photoRepository,
    );

    final result = await queue.processPendingUploads();

    expect(result.failed, 1);
    final photo = photoRepository.getById(id)!;
    expect(photo.isUploaded, isFalse);
    expect(photo.uploadAttempts, 1);
    expect(photo.nextAttemptAt, isNotNull);
    expect(photo.localPath, isNotNull);
  });
}
