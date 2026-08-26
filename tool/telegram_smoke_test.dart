// Dev-only live-API harness — never bundled into the app. Exercises the
// real Telegram Bot API end-to-end before any UI exists:
//
//   dart run tool/telegram_smoke_test.dart <bot_token>
//
// or with the token in an environment variable:
//
//   FRAMEFLOW_BOT_TOKEN=... dart run tool/telegram_smoke_test.dart
//
// You must have already sent the bot at least one direct message (from the
// Telegram account you want FrameFlow to use) before running this, so
// getUpdates has something to discover a chat_id from.
import 'dart:io';
import 'dart:typed_data';

import 'package:frameflow/services/telegram/telegram_api.dart';
import 'package:frameflow/services/telegram/telegram_client.dart';

Future<void> main(List<String> args) async {
  final token = args.isNotEmpty ? args.first : Platform.environment['FRAMEFLOW_BOT_TOKEN'];
  if (token == null || token.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/telegram_smoke_test.dart <bot_token>\n'
      '   or: FRAMEFLOW_BOT_TOKEN=<bot_token> dart run tool/telegram_smoke_test.dart',
    );
    exit(64);
  }

  final api = TelegramApi(TelegramClient());

  void step(String label) => stdout.writeln('\n=== $label ===');

  step('getMe');
  final me = await api.getMe(token);
  stdout.writeln('Bot: @${me.username ?? me.firstName} (id ${me.id})');

  step('discoverChatId (send the bot a message now if you have not already)');
  final chatId = await api.discoverChatId(
    botToken: token,
    overallTimeout: const Duration(minutes: 2),
  );
  stdout.writeln('Resolved chat_id: $chatId');

  step('sendDocument (dummy payload)');
  final dummyBytes = Uint8List.fromList(List.generate(256, (i) => i % 256));
  final fileRef = await api.sendDocument(
    botToken: token,
    chatId: chatId,
    bytes: dummyBytes,
    filename: 'frameflow_smoke_test.bin',
    caption: 'FrameFlow smoke test — safe to delete.',
  );
  stdout.writeln(
    'Uploaded: file_id=${fileRef.fileId} message_id=${fileRef.messageId} '
    'size=${fileRef.fileSize}',
  );

  step('getFile + download');
  final downloadUrl = await api.getFileDownloadUrl(botToken: token, fileId: fileRef.fileId);
  final downloaded = await api.downloadFile(downloadUrl);
  final matches = downloaded.length == dummyBytes.length &&
      List.generate(downloaded.length, (i) => downloaded[i] == dummyBytes[i])
          .every((b) => b);
  stdout.writeln('Downloaded ${downloaded.length} bytes — matches original: $matches');
  if (!matches) {
    stderr.writeln('FAIL: downloaded bytes did not match the uploaded payload.');
    exit(1);
  }

  step('pinChatMessage');
  await api.pinChatMessage(botToken: token, chatId: chatId, messageId: fileRef.messageId);
  stdout.writeln('Pinned message ${fileRef.messageId}.');

  step('unpinChatMessage');
  await api.unpinChatMessage(botToken: token, chatId: chatId, messageId: fileRef.messageId);
  stdout.writeln('Unpinned message ${fileRef.messageId}.');

  step('deleteMessage (cleanup)');
  await api.deleteMessage(botToken: token, chatId: chatId, messageId: fileRef.messageId);
  stdout.writeln('Deleted the smoke-test message.');

  stdout.writeln('\nAll Telegram API calls succeeded.');
}
