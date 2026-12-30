import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/core/utils/calendar_grid.dart';

void main() {
  group('calendarWeeks', () {
    test('prosinec 2026 začíná v úterý a má 5 týdnů', () {
      final weeks = calendarWeeks(DateTime(2026, 12));

      expect(weeks, hasLength(5));
      expect(weeks.first.first, isNull);
      expect(weeks.first[1], DateTime(2026, 12));
      expect(weeks.last.sublist(0, 4), [
        DateTime(2026, 12, 28),
        DateTime(2026, 12, 29),
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 31),
      ]);
      expect(weeks.last.sublist(4), [null, null, null]);
    });

    test('únor 2027 od pondělí vyjde přesně na 4 týdny', () {
      final weeks = calendarWeeks(DateTime(2027, 2));

      expect(weeks, hasLength(4));
      expect(weeks.first.first, DateTime(2027, 2));
      expect(weeks.last.last, DateTime(2027, 2, 28));
    });

    test('přechod na letní čas nevynechá ani nezdvojí den', () {
      final days = calendarWeeks(DateTime(2027, 3))
          .expand((w) => w)
          .whereType<DateTime>()
          .map((d) => d.day)
          .toList();

      expect(days, [for (var d = 1; d <= 31; d++) d]);
    });

    test('každý týden má 7 políček', () {
      for (var m = 1; m <= 12; m++) {
        for (final week in calendarWeeks(DateTime(2027, m))) {
          expect(week, hasLength(7));
        }
      }
    });
  });

  test('addMonths přechází přes rok oběma směry', () {
    expect(addMonths(DateTime(2026, 12), 1), DateTime(2027));
    expect(addMonths(DateTime(2027), -1), DateTime(2026, 12));
  });

  test('monthOf a dayOf zahodí čas', () {
    final date = DateTime(2026, 12, 29, 17, 45);
    expect(monthOf(date), DateTime(2026, 12));
    expect(dayOf(date), DateTime(2026, 12, 29));
  });

  test('countByDay sečte položky po dnech', () {
    final dates = [
      DateTime(2026, 12, 3, 7),
      DateTime(2026, 12, 3, 19),
      DateTime(2026, 12, 10, 12),
    ];

    expect(countByDay(dates, (d) => d), {
      DateTime(2026, 12, 3): 2,
      DateTime(2026, 12, 10): 1,
    });
  });
}
