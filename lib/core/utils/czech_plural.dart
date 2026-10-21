/// České skloňování podle počtu: „1 cvik", „2 cviky", „5 cviků".
///
/// [one] pro 1, [few] pro 2–4, [many] pro 0 a 5+.
String czechPlural(int count, String one, String few, String many) {
  final word = switch (count) {
    1 => one,
    2 || 3 || 4 => few,
    _ => many,
  };
  return '$count $word';
}
