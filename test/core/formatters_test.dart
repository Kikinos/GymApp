import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/core/utils/duration_formatter.dart';
import 'package:gym_log/core/utils/one_rep_max.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/presentation/router/app_router.dart';

void main() {
  group('české skloňování', () {
    String cviky(int n) => czechPlural(n, 'cvik', 'cviky', 'cviků');

    test('1 / 2–4 / 0 a 5+', () {
      expect(cviky(1), '1 cvik');
      expect(cviky(2), '2 cviky');
      expect(cviky(4), '4 cviky');
      expect(cviky(0), '0 cviků');
      expect(cviky(5), '5 cviků');
      expect(cviky(11), '11 cviků');
    });
  });

  group('váha', () {
    test('kg se zobrazí s jednotkou, null jako pomlčka', () {
      expect(formatWeight(82.5, useLbs: false), '82,5 kg');
      expect(formatWeight(null, useLbs: false), '—');
    });

    test('celé číslo bez „,0“, série z minula', () {
      expect(formatWeightNumber(60, useLbs: false), '60');
      expect(formatWeightNumber(62.5, useLbs: false), '62,5');
      expect(formatPreviousSet(weight: 60, reps: 8, useLbs: false), '60 × 8');
      expect(formatPreviousSet(weight: null, reps: 12, useLbs: false), '× 12');
    });

    test('převod na lbs a zpět', () {
      expect(formatWeight(100, useLbs: true), '220,5 lbs');
      expect(lbsToKg(kgToLbs(80)), closeTo(80, 1e-9));
    });

    test('vstup s desetinnou čárkou se uloží v kg', () {
      expect(parseWeightToKg('62,5', useLbs: false), 62.5);
      expect(parseWeightToKg('220.462', useLbs: true), closeTo(100, 1e-3));
      expect(parseWeightToKg('abc', useLbs: false), isNull);
    });
  });

  group('objem', () {
    test('do 10 tun celé kg, výš tuny s čárkou', () {
      expect(formatVolume(0, useLbs: false), '0 kg');
      expect(formatVolume(2450.4, useLbs: false), '2450 kg');
      expect(formatVolume(12400, useLbs: false), '12,4 t');
    });

    test('v librách tisíce liber', () {
      expect(formatVolume(1000, useLbs: true), '2205 lbs');
      expect(formatVolume(10000, useLbs: true), '22,0 k lbs');
    });
  });

  group('délka', () {
    test('stopky mm:ss, s hodinami hh:mm:ss', () {
      expect(formatDurationHms(65), '01:05');
      expect(formatDurationHms(3725), '01:02:05');
    });

    test('krátký zápis', () {
      expect(formatDurationShort(42), '42 s');
      expect(formatDurationShort(45 * 60), '45 min');
      expect(formatDurationShort(3600), '1 h');
      expect(formatDurationShort(3600 + 15 * 60), '1 h 15 min');
    });
  });

  group('odhad 1RM (Epley)', () {
    test('jedno opakování je přímo váha', () {
      expect(estimatedOneRepMax(100, 1), 100);
    });

    test('víc opakování podle vzorce, zaokrouhleno na setiny', () {
      // 100 × (1 + 5/30) = 116,666… → 116,67
      expect(estimatedOneRepMax(100, 5), 116.67);
    });

    test('bez váhy nebo opakování není co odhadovat', () {
      expect(estimatedOneRepMax(null, 10), isNull);
      expect(estimatedOneRepMax(0, 10), isNull);
      expect(estimatedOneRepMax(80, 0), isNull);
    });
  });

  group('onboarding', () {
    test('dočasné jméno z registrace vyžaduje výběr jména', () {
      expect(needsOnboarding(null), isTrue);
      expect(needsOnboarding(''), isTrue);
      expect(needsOnboarding('user_1a2b3c4d'), isTrue);
    });

    test('vlastní jméno už ne', () {
      expect(needsOnboarding('marek'), isFalse);
      expect(needsOnboarding('superuser_'), isFalse);
    });
  });
}
