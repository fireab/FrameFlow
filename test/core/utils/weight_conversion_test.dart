import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/core/utils/weight_conversion.dart';

void main() {
  group('convertWeight', () {
    test('same unit is a no-op', () {
      expect(convertWeight(70, 'kg', 'kg'), 70);
      expect(convertWeight(150, 'lb', 'lb'), 150);
    });

    test('kg to lb', () {
      expect(convertWeight(1, 'kg', 'lb'), closeTo(2.20462, 0.0001));
    });

    test('lb to kg', () {
      expect(convertWeight(2.2046226218, 'lb', 'kg'), closeTo(1, 0.0001));
    });

    test('round trip is stable', () {
      final back = convertWeight(convertWeight(83.4, 'kg', 'lb'), 'lb', 'kg');
      expect(back, closeTo(83.4, 0.0001));
    });
  });

  group('formatWeight', () {
    test('drops a redundant .0', () {
      expect(formatWeight(70.0), '70');
    });

    test('keeps a single decimal', () {
      expect(formatWeight(70.45), '70.5');
    });

    test('rounds to the nearest tenth', () {
      expect(formatWeight(70.449), '70.4');
    });
  });
}
