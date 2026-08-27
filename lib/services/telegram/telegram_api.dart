import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/constants.dart';
import '../../core/errors/app_exceptions.dart';
import 'telegram_client.dart';
import 'telegram_models.dart';

/// Typed façade over the Telegram Bot API methods FrameFlow actually uses.
/// Everything else in the app calls through here, never [TelegramClient]
/// directly.
class TelegramApi {
  final TelegramClient _client;

  TelegramApi(this._client);

  Future<TelegramUser> getMe(String botToken) async {
    final result = await _client.get(botToken, 'getMe') as Map<String, dynamic>;
    return TelegramUser.fromJson(result);
  }

  Future<List<TelegramUpdate>> getUpdates({
    required String botToken,
    int? offset,
    int timeoutSeconds = 30,
  }) async {
    final result = await _client.get(
      botToken,
      'getUpdates',
      query: {'offset': ?offset, 'timeout': timeoutSeconds},
    ) as List<dynamic>;
    return result
        .cast<Map<String, dynamic>>()
        .map(TelegramUpdate.fromJson)
        .toList();
  }

  /// Onboarding helper (SRS FR-1.3): long-polls `getUpdates` until a
  /// message with a `chat.id` shows up, advancing the offset so the same
  /// update is never re-delivered.
  Future<int> discoverChatId({
    required String botToken,
    Duration pollInterval = const Duration(seconds: 2),
    Duration overallTimeout = const Duration(minutes: 5),
  }) async {
    final deadline = DateTime.now().add(overallTimeout);
    int? offset;

    while (DateTime.now().isBefore(deadline)) {
      final updates = await getUpdates(
        botToken: botToken,
        offset: offset,
        timeoutSeconds: 5,
      );
      for (final update in updates) {
        offset = update.updateId + 1;
        final chatId = update.message?.chatId;
        if (chatId != null && chatId != 0) {
          return chatId;
        }
      }
      if (updates.isEmpty) {
        await Future.delayed(pollInterval);
      }
    }
    throw const TelegramSetupTimeoutException(
      'Timed out waiting for a message to the bot — send it any message and try again.',
    );
  }

  Future<TelegramFileRef> sendDocument({
    required String botToken,
    required int chatId,
    required Uint8List bytes,
    required String filename,
    String? caption,
  }) async {
    final form = FormData.fromMap({
      'chat_id': chatId,
      'caption': ?caption,
      'document': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final result = await _client.postMultipart(
      botToken,
      'sendDocument',
      form,
    ) as Map<String, dynamic>;
    return TelegramFileRef.fromSendDocumentResult(result);
  }

  Future<Uri> getFileDownloadUrl({
    required String botToken,
    required String fileId,
  }) async {
    final result = await _client.get(
      botToken,
      'getFile',
      query: {'file_id': fileId},
    ) as Map<String, dynamic>;
    final info = TelegramFileInfo.fromJson(result);
    if ((info.fileSize ?? 0) > AppConstants.telegramGetFileLimitBytes) {
      throw TelegramFileTooLargeException(
        'File $fileId is ${info.fileSize} bytes, over the 20MB getFile limit.',
        info.fileSize!,
      );
    }
    final filePath = info.filePath;
    if (filePath == null) {
      throw const TelegramBadRequestException('getFile returned no file_path.');
    }
    return Uri.parse(
      '${AppConstants.telegramApiBase}/file/bot$botToken/$filePath',
    );
  }

  Future<Uint8List> downloadFile(Uri url) async {
    final dio = Dio();
    final response = await dio.get<List<int>>(
      url.toString(),
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null) {
      throw const TelegramNetworkException('Empty file download response.');
    }
    return Uint8List.fromList(bytes);
  }

  Future<TelegramChat> getChat({
    required String botToken,
    required int chatId,
  }) async {
    final result = await _client.get(
      botToken,
      'getChat',
      query: {'chat_id': chatId},
    ) as Map<String, dynamic>;
    return TelegramChat.fromJson(result);
  }

  Future<void> pinChatMessage({
    required String botToken,
    required int chatId,
    required int messageId,
    bool disableNotification = true,
  }) => _client.postJson(
    botToken,
    'pinChatMessage',
    body: {
      'chat_id': chatId,
      'message_id': messageId,
      'disable_notification': disableNotification,
    },
  );

  Future<void> unpinChatMessage({
    required String botToken,
    required int chatId,
    required int messageId,
  }) => _client.postJson(
    botToken,
    'unpinChatMessage',
    body: {'chat_id': chatId, 'message_id': messageId},
  );

  Future<void> deleteMessage({
    required String botToken,
    required int chatId,
    required int messageId,
  }) => _client.postJson(
    botToken,
    'deleteMessage',
    body: {'chat_id': chatId, 'message_id': messageId},
  );
}
