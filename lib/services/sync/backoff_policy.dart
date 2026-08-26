import 'dart:math';

import '../../core/constants.dart';

/// SRS NFR 4.3: exponential backoff for failed sync attempts. Never gives
/// up permanently — a photo's local `.bin` and DB record are the user's
/// only pre-upload copy, so retrying forever at a capped interval is
/// correct where a dead-letter policy would not be.
class ExponentialBackoff {
  final Duration base;
  final double factor;
  final Duration cap;
  final Random _random;

  ExponentialBackoff({
    Duration? base,
    double? factor,
    Duration? cap,
    Random? random,
  })  : base = base ?? AppConstants.backoffBase,
        factor = factor ?? AppConstants.backoffFactor,
        cap = cap ?? AppConstants.backoffCap,
        _random = random ?? Random();

  /// [attempt] is 1-indexed (the first failure -> attempt=1).
  Duration nextDelay(int attempt) {
    final raw = base.inMilliseconds * pow(factor, attempt - 1);
    final capped = min(raw, cap.inMilliseconds.toDouble());
    final jitterFactor = 0.8 + _random.nextDouble() * 0.4; // ±20%
    return Duration(milliseconds: (capped * jitterFactor).round());
  }
}
