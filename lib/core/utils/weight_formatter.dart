const _kgToLbs = 2.20462;

/// Converts kg to lbs for display.
double kgToLbs(double kg) => kg * _kgToLbs;

/// Converts lbs to kg for storage.
double lbsToKg(double lbs) => lbs / _kgToLbs;

/// Formats weight for display based on unit preference.
String formatWeight(double? kg, {required bool useLbs, int decimals = 1}) {
  if (kg == null) return '—';
  final value = useLbs ? kgToLbs(kg) : kg;
  final unit = useLbs ? 'lbs' : 'kg';
  return '${value.toStringAsFixed(decimals)} $unit';
}

/// Parses user input weight to kg for storage.
double? parseWeightToKg(String input, {required bool useLbs}) {
  final parsed = double.tryParse(input.replaceAll(',', '.'));
  if (parsed == null) return null;
  return useLbs ? lbsToKg(parsed) : parsed;
}
