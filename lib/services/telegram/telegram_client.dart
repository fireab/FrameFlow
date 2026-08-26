import 'package:dio/dio.dart';

import '../../core/constants.dart';
import '../../core/errors/app_exceptions.dart';
import '../sync/backoff_policy.dart';

/// Low-level Telegram Bot API transport: builds the per-token base URL,
/// unwraps Telegram's `{ok, result}` / `{ok:false, error_code, description,
/// parameters}` envelope, and retries 429s (respecting `retry_after`) and
/// transient network/5xx failures under [ExponentialBackoff]. Everything
/// else in `services/telegram/` calls through here rather than touching
/// [Dio] directly.
///
/// `result` is returned as `dynamic` rather than forced into a `Map`
/// because its shape varies by method — most return an object (`getMe`,
/// `getChat`, `sendDocument`), but `getUpdates` returns a JSON array.
/// Callers in `telegram_api.dart` cast to whichever shape that endpoint
/// actually returns.
class TelegramClient {
  final Dio _dio;
  final ExponentialBackoff _backoff;
  final int _maxAttempts;

  TelegramClient({Dio? dio, ExponentialBackoff? backoff, int maxAttempts = 5})
      : _dio = dio ?? Dio(),
        _backoff = backoff ?? ExponentialBackoff(),
        _maxAttempts = maxAttempts,
        assert(maxAttempts > 0);

  String _baseUrl(String botToken) =>
      '${AppConstants.telegramApiBase}/bot$botToken';

  Future<dynamic> get(
    String botToken,
    String method, {
    Map<String, dynamic>? query,
  }) =>
      _requestWithRetry(
        () => _dio.get<Map<String, dynamic>>(
          '${_baseUrl(botToken)}/$method',
          queryParameters: query,
        ),
      );

  Future<dynamic> postJson(
    String botToken,
    String method, {
    Map<String, dynamic>? body,
  }) =>
      _requestWithRetry(
        () => _dio.post<Map<String, dynamic>>(
          '${_baseUrl(botToken)}/$method',
          data: body,
        ),
      );

  Future<dynamic> postMultipart(
    String botToken,
    String method,
    FormData form,
  ) =>
      _requestWithRetry(
        () => _dio.post<Map<String, dynamic>>(
          '${_baseUrl(botToken)}/$method',
          data: form,
        ),
      );

  Future<dynamic> _requestWithRetry(
    Future<Response<Map<String, dynamic>>> Function() send,
  ) async {
    var attempt = 0;
    while (true) {
      attempt++;
      try {
        final response = await send();
        return _unwrap(response.data);
      } on TelegramRateLimitedException catch (e) {
        if (attempt >= _maxAttempts) rethrow;
        await Future.delayed(e.retryAfter);
      } on DioException catch (e) {
        final classified = _classifyDioException(e);
        if (classified is TelegramNetworkException && attempt < _maxAttempts) {
          await Future.delayed(_backoff.nextDelay(attempt));
          continue;
        }
        throw classified;
      }
    }
  }

  dynamic _unwrap(Map<String, dynamic>? data) {
    if (data == null) {
      throw const TelegramNetworkException('Empty response body.');
    }
    final ok = data['ok'] as bool? ?? false;
    if (ok) {
      return data['result'];
    }

    final errorCode = data['error_code'] as int?;
    final description = data['description'] as String? ?? 'Unknown error';
    final parameters = data['parameters'] as Map<String, dynamic>?;

    if (errorCode == 429) {
      final retryAfterSeconds = parameters?['retry_after'] as int? ?? 1;
      throw TelegramRateLimitedException(
        description,
        Duration(seconds: retryAfterSeconds),
      );
    }
    if (errorCode == 401 || errorCode == 403) {
      throw TelegramAuthException(description);
    }
    if (errorCode != null && errorCode >= 500) {
      throw TelegramNetworkException(description);
    }
    throw TelegramBadRequestException(description);
  }

  AppException _classifyDioException(DioException e) {
    final response = e.response;
    if (response != null) {
      // A non-2xx response with a Telegram JSON body still reaches here
      // when Dio's validateStatus rejects it before _unwrap runs — try to
      // unwrap it for a precise classification, falling back to network.
      final data = response.data;
      if (data is Map<String, dynamic>) {
        try {
          _unwrap(data);
        } on AppException catch (classified) {
          return classified;
        }
      }
      return TelegramNetworkException(
        'HTTP ${response.statusCode}: ${e.message}',
      );
    }
    return TelegramNetworkException(e.message ?? 'Network error');
  }
}
