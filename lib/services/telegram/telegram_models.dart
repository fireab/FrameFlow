/// Thin, hand-written parsers over Telegram Bot API JSON responses — only
/// the fields FrameFlow actually needs, not a full API binding.
class TelegramUser {
  final int id;
  final bool isBot;
  final String firstName;
  final String? username;

  TelegramUser({
    required this.id,
    required this.isBot,
    required this.firstName,
    this.username,
  });

  factory TelegramUser.fromJson(Map<String, dynamic> json) => TelegramUser(
    id: json['id'] as int,
    isBot: json['is_bot'] as bool? ?? false,
    firstName: json['first_name'] as String? ?? '',
    username: json['username'] as String?,
  );
}

class TelegramMessage {
  final int messageId;
  final int chatId;
  final TelegramDocument? document;

  TelegramMessage({
    required this.messageId,
    required this.chatId,
    this.document,
  });

  factory TelegramMessage.fromJson(Map<String, dynamic> json) {
    final chat = json['chat'] as Map<String, dynamic>?;
    final doc = json['document'] as Map<String, dynamic>?;
    return TelegramMessage(
      messageId: json['message_id'] as int,
      chatId: chat != null ? chat['id'] as int : 0,
      document: doc != null ? TelegramDocument.fromJson(doc) : null,
    );
  }
}

class TelegramDocument {
  final String fileId;
  final String fileUniqueId;
  final int? fileSize;
  final String? fileName;

  TelegramDocument({
    required this.fileId,
    required this.fileUniqueId,
    this.fileSize,
    this.fileName,
  });

  factory TelegramDocument.fromJson(Map<String, dynamic> json) =>
      TelegramDocument(
        fileId: json['file_id'] as String,
        fileUniqueId: json['file_unique_id'] as String,
        fileSize: json['file_size'] as int?,
        fileName: json['file_name'] as String?,
      );
}

/// A single `getUpdates` item. FrameFlow only cares about updates that
/// carry a `message.chat.id` — that's how BYOT onboarding discovers the
/// destination chat (SRS FR-1.3).
class TelegramUpdate {
  final int updateId;
  final TelegramMessage? message;

  TelegramUpdate({required this.updateId, this.message});

  factory TelegramUpdate.fromJson(Map<String, dynamic> json) {
    final msg = json['message'] as Map<String, dynamic>?;
    return TelegramUpdate(
      updateId: json['update_id'] as int,
      message: msg != null ? TelegramMessage.fromJson(msg) : null,
    );
  }
}

class TelegramChat {
  final int id;
  final String type;
  final String? title;
  final TelegramMessage? pinnedMessage;

  TelegramChat({
    required this.id,
    required this.type,
    this.title,
    this.pinnedMessage,
  });

  factory TelegramChat.fromJson(Map<String, dynamic> json) {
    final pinned = json['pinned_message'] as Map<String, dynamic>?;
    return TelegramChat(
      id: json['id'] as int,
      type: json['type'] as String? ?? 'private',
      title: json['title'] as String?,
      pinnedMessage: pinned != null ? TelegramMessage.fromJson(pinned) : null,
    );
  }
}

/// Result of `sendDocument` — deliberately keeps [messageId] alongside the
/// file reference, since `pinChatMessage` pins by message id, not file id.
class TelegramFileRef {
  final String fileId;
  final String fileUniqueId;
  final int? fileSize;
  final int messageId;

  TelegramFileRef({
    required this.fileId,
    required this.fileUniqueId,
    required this.messageId,
    this.fileSize,
  });

  factory TelegramFileRef.fromSendDocumentResult(
    Map<String, dynamic> resultJson,
  ) {
    final doc = resultJson['document'] as Map<String, dynamic>;
    return TelegramFileRef(
      fileId: doc['file_id'] as String,
      fileUniqueId: doc['file_unique_id'] as String,
      fileSize: doc['file_size'] as int?,
      messageId: resultJson['message_id'] as int,
    );
  }
}

class TelegramFileInfo {
  final String fileId;
  final int? fileSize;
  final String? filePath;

  TelegramFileInfo({required this.fileId, this.fileSize, this.filePath});

  factory TelegramFileInfo.fromJson(Map<String, dynamic> json) =>
      TelegramFileInfo(
        fileId: json['file_id'] as String,
        fileSize: json['file_size'] as int?,
        filePath: json['file_path'] as String?,
      );
}
