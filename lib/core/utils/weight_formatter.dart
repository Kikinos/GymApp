const _kgToLbs = 2.20462;

/// Converts kg to lbs for display.
double kgToLbs(double kg) => kg * _kgToLbs;

/// Converts lbs to kg for storage.
double lbsToKg(double lbs) => lbs / _kgToLbs;

/// Váha pro zobrazení v jednotkách uživatele, např. „82,5 kg“.
String formatWeight(double? kg, {required bool useLbs, int decimals = 1}) {
  if (kg == null) return '—';
  final unit = useLbs ? 'lbs' : 'kg';
  return '${formatWeightNumber(kg, useLbs: useLbs, decimals: decimals)} $unit';
}

/// Číslo váhy bez jednotky s desetinnou čárkou; „,0“ se vynechá
/// (60 → „60“, 62,5 → „62,5“).
String formatWeightNumber(
  double kg, {
  required bool useLbs,
  int decimals = 1,
}) {
  final value = useLbs ? kgToLbs(kg) : kg;
  var text = value.toStringAsFixed(decimals);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'\.?0+$'), '');
  }
  return text.replaceAll('.', ',');
}

/// Série z minulého tréninku pro sloupec MINULE: „60 × 8“, bez váhy „× 12“.
String formatPreviousSet({
  required double? weight,
  required int reps,
  required bool useLbs,
}) {
  if (weight == null || weight <= 0) return '× $reps';
  return '${formatWeightNumber(weight, useLbs: useLbs)} × $reps';
}

/// Objem tréninku (součet váha × opakování) pro zobrazení.
///
/// Do 10 tun v kg/lbs bez desetinných míst, výš v tunách (resp. tisících
/// liber) — „12,4 t“ se vejde i do úzké dlaždice statistik.
String formatVolume(double kg, {required bool useLbs}) =>
    formatVolumeValue(useLbs ? kgToLbs(kg) : kg, useLbs: useLbs);

/// Jako [formatVolume], ale [value] je už v jednotkách zobrazení.
String formatVolumeValue(double value, {required bool useLbs}) {
  if (value < 10000) {
    return '${value.round()} ${useLbs ? 'lbs' : 'kg'}';
  }
  final thousands = (value / 1000).toStringAsFixed(1).replaceAll('.', ',');
  return useLbs ? '$thousands k lbs' : '$thousands t';
}

/// Parses user input weight to kg for storage.
double? parseWeightToKg(String input, {required bool useLbs}) {
  final parsed = double.tryParse(input.replaceAll(',', '.'));
  if (parsed == null) return null;
  return useLbs ? lbsToKg(parsed) : parsed;
}
