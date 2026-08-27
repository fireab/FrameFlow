/// A gallery-friendly filename for an exported photo, based on when it
/// was captured (not when it's being exported) so photos saved together
/// still sort/identify by the date they actually represent.
String photoExportFilename(DateTime capturedAt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'FrameFlow_${capturedAt.year}${two(capturedAt.month)}${two(capturedAt.day)}'
      '_${two(capturedAt.hour)}${two(capturedAt.minute)}${two(capturedAt.second)}';
}
