/// Požadavky na heslo při registraci.
///
/// Speciální znaky jsou stejná sada, jakou uznává Supabase Auth, aby
/// aplikace neoznačila heslo za vyhovující, které pak server odmítne.
enum PasswordRule {
  minLength('Alespoň $passwordMinLength znaků'),
  uppercase('Velké písmeno'),
  digit('Číslice'),
  special('Speciální znak (např. ! ? # @ _)');

  const PasswordRule(this.label);

  /// Text položky v checklistu pod polem pro heslo.
  final String label;

  bool isMetBy(String password) => switch (this) {
        PasswordRule.minLength => password.length >= passwordMinLength,
        PasswordRule.uppercase => _uppercase.hasMatch(password),
        PasswordRule.digit => _digit.hasMatch(password),
        PasswordRule.special =>
          password.split('').any(passwordSymbols.contains),
      };
}

const passwordMinLength = 8;

/// Speciální znaky, které uznává Supabase Auth.
const passwordSymbols = r'''!@#$%^&*()_+-=[]{};'\:"|<>?,./`~''';

/// Velké písmeno včetně české diakritiky (Č, Ř, Ž…).
final _uppercase = RegExp(r'\p{Lu}', unicode: true);
final _digit = RegExp('[0-9]');

/// Pravidla, která [password] zatím nesplňuje (v pořadí checklistu).
List<PasswordRule> unmetPasswordRules(String password) =>
    PasswordRule.values.where((r) => !r.isMetBy(password)).toList();

/// Jednoduchá kontrola tvaru e-mailu před odesláním na server.
bool looksLikeEmail(String email) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(email.trim());
