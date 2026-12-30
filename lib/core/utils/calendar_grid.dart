/// Pomocné výpočty pro měsíční kalendář historie.
///
/// Všechno pracuje v místním čase a staví data konstruktorem
/// `DateTime(rok, měsíc, den)`. Sčítání dnů přes `Duration` by se při
/// přechodu na letní čas posunulo o hodinu a den by „utekl“.
library;

/// První den měsíce, do kterého patří [date].
DateTime monthOf(DateTime date) => DateTime(date.year, date.month);

/// Den bez času — klíč pro seskupení tréninků podle dne.
DateTime dayOf(DateTime date) => DateTime(date.year, date.month, date.day);

/// Měsíc posunutý o [delta] (záporně do minulosti). Přetečení přes rok
/// dopočítá konstruktor `DateTime` sám.
DateTime addMonths(DateTime month, int delta) =>
    DateTime(month.year, month.month + delta);

/// Týdny měsíce [month] od pondělí do neděle. Políčka před prvním a za
/// posledním dnem měsíce jsou `null`, každý týden má právě 7 položek.
List<List<DateTime?>> calendarWeeks(DateTime month) {
  final first = DateTime(month.year, month.month);
  // Nultý den následujícího měsíce = poslední den tohoto.
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  final leading = first.weekday - DateTime.monday;

  final cells = <DateTime?>[
    for (var i = 0; i < leading; i++) null,
    for (var d = 1; d <= daysInMonth; d++) DateTime(month.year, month.month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return [
    for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7),
  ];
}

/// Spočítá, kolik položek připadá na jednotlivé dny (místní čas).
Map<DateTime, int> countByDay<T>(
  Iterable<T> items,
  DateTime Function(T item) dateOf,
) {
  final counts = <DateTime, int>{};
  for (final item in items) {
    final day = dayOf(dateOf(item).toLocal());
    counts[day] = (counts[day] ?? 0) + 1;
  }
  return counts;
}
