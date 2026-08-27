const double kgToLbFactor = 2.2046226218;

/// Converts a weight [value] from [fromUnit] to [toUnit] ('kg' | 'lb').
/// A no-op when the units already match, so callers can call this
/// unconditionally without special-casing the common case.
double convertWeight(double value, String fromUnit, String toUnit) {
  if (fromUnit == toUnit) return value;
  return fromUnit == 'kg' ? value * kgToLbFactor : value / kgToLbFactor;
}

String formatWeight(double value) {
  final rounded = (value * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1);
}
