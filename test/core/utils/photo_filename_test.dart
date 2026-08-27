import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/core/utils/photo_filename.dart';

void main() {
  test('formats a zero-padded, sortable timestamp', () {
    expect(
      photoExportFilename(DateTime(2026, 1, 5, 7, 3, 9)),
      'FrameFlow_20260105_070309',
    );
  });

  test('uses capturedAt, not export time', () {
    expect(
      photoExportFilename(DateTime(2024, 12, 31, 23, 59, 1)),
      'FrameFlow_20241231_235901',
    );
  });
}
