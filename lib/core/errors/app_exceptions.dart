/// Base type for all app-specific exceptions so callers can catch
/// `AppException` broadly where they only care "did our own logic fail"
/// vs. letting unexpected platform/plugin exceptions propagate untouched.
abstract class AppException implements Exception {
  final String message;
  const AppException(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

// --- Telegram -----------------------------------------------------------

class TelegramAuthException extends AppException {
  const TelegramAuthException(super.message);
}

class TelegramBadRequestException extends AppException {
  const TelegramBadRequestException(super.message);
}

class TelegramRateLimitedException extends AppException {
  final Duration retryAfter;
  const TelegramRateLimitedException(super.message, this.retryAfter);
}

class TelegramNetworkException extends AppException {
  const TelegramNetworkException(super.message);
}

class TelegramFileTooLargeException extends AppException {
  final int sizeBytes;
  const TelegramFileTooLargeException(super.message, this.sizeBytes);
}

class TelegramSetupTimeoutException extends AppException {
  const TelegramSetupTimeoutException(super.message);
}

// --- Crypto ---------------------------------------------------------------

class CryptoException extends AppException {
  const CryptoException(super.message);
}

class WrongRecoveryCodeException extends CryptoException {
  const WrongRecoveryCodeException()
    : super('Recovery code did not decrypt the backup — it may be wrong.');
}

class MissingKeyException extends CryptoException {
  const MissingKeyException()
    : super('No encryption key found in secure storage.');
}

// --- Sync / capture --------------------------------------------------------

class SyncException extends AppException {
  const SyncException(super.message);
}

class CaptureException extends AppException {
  const CaptureException(super.message);
}

class ImageTooLargeAfterCompressionException extends CaptureException {
  const ImageTooLargeAfterCompressionException(super.message);
}

/// Capture outside an Active Flow — none exists, or the current one
/// hasn't started yet.
class NoActiveFlowException extends CaptureException {
  const NoActiveFlowException()
    : super("You don't have an active Flow right now.");
}

class DailyPhotoLimitReachedException extends CaptureException {
  final int limit;
  const DailyPhotoLimitReachedException(this.limit)
    : super("You've reached today's limit of $limit photo(s).");
}

// --- Backup -----------------------------------------------------------------

class NoBackupFoundException extends AppException {
  const NoBackupFoundException(super.message);
}
