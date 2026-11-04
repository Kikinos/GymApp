import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/data/datasources/supabase/supabase_auth_datasource.dart';

void main() {
  const isTaken = SupabaseProfileDataSource.isUsernameTakenError;

  test('obsazené jméno: porušení unikátního indexu jména', () {
    expect(
      isTaken(
        '23505',
        'duplicate key value violates unique constraint '
            '"profiles_username_lower_key"',
      ),
      isTrue,
    );
  });

  test('jiná unikátnost (primární klíč) se za obsazené jméno nevydává', () {
    expect(
      isTaken(
        '23505',
        'duplicate key value violates unique constraint "profiles_pkey"',
      ),
      isFalse,
    );
  });

  test('jiná chyba databáze není obsazené jméno', () {
    expect(
      isTaken('23514', 'violates check constraint "profiles_username_format"'),
      isFalse,
    );
  });
}
