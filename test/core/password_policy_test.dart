import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/errors/auth_error_messages.dart';
import 'package:gym_log/core/utils/password_policy.dart';

void main() {
  group('požadavky na heslo', () {
    test('silné heslo splní všechny', () {
      expect(unmetPasswordRules('Silne#Heslo7'), isEmpty);
    });

    test('prázdné heslo nesplní žádný', () {
      expect(unmetPasswordRules(''), PasswordRule.values);
    });

    test('vrací přesně chybějící požadavky', () {
      expect(unmetPasswordRules('kratke1'), [
        PasswordRule.minLength,
        PasswordRule.uppercase,
        PasswordRule.special,
      ]);
      expect(unmetPasswordRules('Bez_cislic'), [PasswordRule.digit]);
    });

    test('velké písmeno může mít diakritiku', () {
      expect(PasswordRule.uppercase.isMetBy('řeka Č'), isTrue);
      expect(PasswordRule.uppercase.isMetBy('řeka č'), isFalse);
    });

    test('přesně 8 znaků stačí, 7 ne', () {
      expect(PasswordRule.minLength.isMetBy('Aa1!aaaa'), isTrue);
      expect(PasswordRule.minLength.isMetBy('Aa1!aaa'), isFalse);
    });

    test('speciální znak je ze sady Supabase, mezera ani € se nepočítá', () {
      for (final symbol in ['!', '@', '_', '-', '.', '~', '"', r'\']) {
        expect(
          PasswordRule.special.isMetBy('abc$symbol'),
          isTrue,
          reason: symbol,
        );
      }
      expect(PasswordRule.special.isMetBy('abc def'), isFalse);
      expect(PasswordRule.special.isMetBy('abc€'), isFalse);
    });

    test('tvar e-mailu', () {
      expect(looksLikeEmail(' jan.novak@seznam.cz '), isTrue);
      expect(looksLikeEmail('jan.novak@seznam'), isFalse);
      expect(looksLikeEmail('jan novak@seznam.cz'), isFalse);
      expect(looksLikeEmail('jan.novak'), isFalse);
    });
  });

  group('české hlášky podle kódu chyby Supabase', () {
    test('slabé heslo podle důvodu', () {
      expect(
        czechAuthMessage(
          'x',
          code: 'weak_password',
          weakPasswordReasons: [
            'length',
          ],
        ),
        AppStrings.errorPasswordTooShort,
      );
      expect(
        czechAuthMessage(
          'x',
          code: 'weak_password',
          weakPasswordReasons: [
            'characters',
          ],
        ),
        AppStrings.errorPasswordCharacters,
      );
      expect(
        czechAuthMessage(
          'x',
          code: 'weak_password',
          weakPasswordReasons: [
            'pwned',
          ],
        ),
        AppStrings.errorPasswordPwned,
      );
    });

    test('registrace', () {
      expect(
        czechAuthMessage('x', code: 'user_already_exists'),
        AppStrings.errorEmailTaken,
      );
      expect(
        czechAuthMessage('x', code: 'email_address_invalid'),
        AppStrings.errorEmailRejected,
      );
      expect(
        czechAuthMessage('x', code: 'signup_disabled'),
        AppStrings.errorSignupDisabled,
      );
      expect(
        czechAuthMessage('x', code: 'over_email_send_rate_limit'),
        AppStrings.errorEmailRateLimit,
      );
    });

    test('bez kódu rozhodne text zprávy', () {
      expect(
        czechAuthMessage(
          'Password should contain at least one character of each: '
          'abcdefghijklmnopqrstuvwxyz, ABCDEFGHIJKLMNOPQRSTUVWXYZ, 0123456789',
        ),
        AppStrings.errorPasswordCharacters,
      );
      expect(
        czechAuthMessage('Password should be at least 8 characters.'),
        AppStrings.errorPasswordTooShort,
      );
      expect(
        czechAuthMessage('Email address "a@example.com" is invalid'),
        AppStrings.errorEmailRejected,
      );
    });

    test('výpadek sítě má přednost před kódem', () {
      expect(
        czechAuthMessage(
          'ClientException with SocketException: Failed host lookup',
          code: 'unexpected_failure',
        ),
        AppStrings.errorNoConnection,
      );
    });

    test('neznámý kód a text vrátí obecnou hlášku', () {
      expect(
        czechAuthMessage('Something odd', code: 'bad_json'),
        AppStrings.errorGeneric,
      );
    });
  });
}
