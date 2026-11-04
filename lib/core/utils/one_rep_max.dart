/// Odhad maxima na jedno opakování (1RM) Epleyho vzorcem.
///
/// 1RM ≈ váha × (1 + opakování / 30); u jednoho opakování je to přímo váha.
/// Bez váhy nebo opakování vrací null. Stejný výpočet dělá databáze
/// (funkce `estimated_one_rep_max`), aby klient i server hodnotily
/// rekordy stejně.
double? estimatedOneRepMax(double? weight, int reps) {
  if (weight == null || weight <= 0 || reps <= 0) return null;
  if (reps == 1) return weight;
  return (weight * (1 + reps / 30) * 100).roundToDouble() / 100;
}
