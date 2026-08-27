import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/core/errors/app_exceptions.dart';
import 'package:frameflow/services/sync/backoff_policy.dart';
import 'package:frameflow/services/telegram/telegram_api.dart';
import 'package:frameflow/services/telegram/telegram_client.dart';

/// A minimal [HttpClientAdapter] fake: each test queues up canned
/// `(statusCode, jsonBody)` responses (or a network-failure marker) that
/// are handed out to requests in order, so we can exercise retry/backoff
/// and error classification without a real Telegram server or a mocking
/// framework dependency.
class _ScriptedAdapter implements HttpClientAdapter {
  final List<_ScriptedResponse> _script;
  int _index = 0;
  final List<String> requestedPaths = [];

  _ScriptedAdapter(this._script);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedPaths.add(options.path);
    if (_index >= _script.length) {
      throw StateError(
        'No more scripted responses (requested ${options.path})',
      );
    }
    final next = _script[_index++];
    if (next.networkError) {
      throw DioException(
        requestOptions: options,
        message: 'simulated network failure',
      );
    }
    final bodyBytes = utf8.encode(jsonEncode(next.body));
    return ResponseBody.fromBytes(
      bodyBytes,
      next.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _ScriptedResponse {
  final int statusCode;
  final Map<String, dynamic> body;
  final bool networkError;

  _ScriptedResponse(this.statusCode, this.body) : networkError = false;
  _ScriptedResponse.networkFailure()
    : statusCode = 0,
      body = const {},
      networkError = true;
}

TelegramClient _clientWith(List<_ScriptedResponse> script) {
  final dio = Dio()..httpClientAdapter = _ScriptedAdapter(script);
  return TelegramClient(
    dio: dio,
    backoff: ExponentialBackoff(base: const Duration(milliseconds: 1)),
    maxAttempts: 3,
  );
}

void main() {
  group('TelegramApi.getMe', () {
    test('parses a successful getMe response', () async {
      final client = _clientWith([
        _ScriptedResponse(200, {
          'ok': true,
          'result': {'id': 42, 'is_bot': true, 'first_name': 'FrameFlowBot'},
        }),
      ]);
      final api = TelegramApi(client);

      final user = await api.getMe('fake-token');
      expect(user.id, 42);
      expect(user.isBot, isTrue);
      expect(user.firstName, 'FrameFlowBot');
    });

    test('throws TelegramAuthException on a 401/ok:false response', () async {
      final client = _clientWith([
        _ScriptedResponse(200, {
          'ok': false,
          'error_code': 401,
          'description': 'Unauthorized',
        }),
      ]);
      final api = TelegramApi(client);

      expect(
        () => api.getMe('bad-token'),
        throwsA(isA<TelegramAuthException>()),
      );
    });
  });

  group('TelegramApi.getUpdates', () {
    test('parses the array-shaped result correctly', () async {
      final client = _clientWith([
        _ScriptedResponse(200, {
          'ok': true,
          'result': [
            {
              'update_id': 1001,
              'message': {
                'message_id': 5,
                'chat': {'id': 987654, 'type': 'private'},
              },
            },
          ],
        }),
      ]);
      final api = TelegramApi(client);

      final updates = await api.getUpdates(botToken: 'fake-token');
      expect(updates, hasLength(1));
      expect(updates.single.updateId, 1001);
      expect(updates.single.message?.chatId, 987654);
    });
  });

  group('retry/backoff behavior', () {
    test(
      'retries a 429 and succeeds once retry_after has been honored',
      () async {
        final client = _clientWith([
          _ScriptedResponse(200, {
            'ok': false,
            'error_code': 429,
            'description': 'Too Many Requests',
            'parameters': {'retry_after': 0}, // 0s so the test stays fast
          }),
          _ScriptedResponse(200, {
            'ok': true,
            'result': {'id': 1, 'is_bot': true, 'first_name': 'Bot'},
          }),
        ]);
        final api = TelegramApi(client);

        final user = await api.getMe('fake-token');
        expect(user.id, 1);
      },
    );

    test(
      'retries a transient network failure under backoff then succeeds',
      () async {
        final client = _clientWith([
          _ScriptedResponse.networkFailure(),
          _ScriptedResponse(200, {
            'ok': true,
            'result': {'id': 7, 'is_bot': true, 'first_name': 'Bot'},
          }),
        ]);
        final api = TelegramApi(client);

        final user = await api.getMe('fake-token');
        expect(user.id, 7);
      },
    );

    test(
      'gives up after exhausting max attempts on repeated network failures',
      () async {
        final client = _clientWith([
          _ScriptedResponse.networkFailure(),
          _ScriptedResponse.networkFailure(),
          _ScriptedResponse.networkFailure(),
        ]);
        final api = TelegramApi(client);

        expect(
          () => api.getMe('fake-token'),
          throwsA(isA<TelegramNetworkException>()),
        );
      },
    );
  });

  group('sendDocument', () {
    test('captures both file_id and message_id from the response', () async {
      final client = _clientWith([
        _ScriptedResponse(200, {
          'ok': true,
          'result': {
            'message_id': 321,
            'document': {
              'file_id': 'FILE123',
              'file_unique_id': 'UNIQ123',
              'file_size': 4096,
            },
          },
        }),
      ]);
      final api = TelegramApi(client);

      final ref = await api.sendDocument(
        botToken: 'fake-token',
        chatId: 1,
        bytes: Uint8List.fromList([1, 2, 3]),
        filename: 'photo.bin',
      );

      expect(ref.fileId, 'FILE123');
      expect(ref.messageId, 321);
    });
  });
}
