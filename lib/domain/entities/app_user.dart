/// Přihlášený uživatel z pohledu aplikace.
///
/// Doména nezná typy Supabase (`User`, `Session`) — kdyby se změnil
/// poskytovatel přihlášení, změní se jen datová vrstva.
class AppUser {
  const AppUser({required this.id, this.email});

  /// ID účtu (= `auth.users.id` = `profiles.id`).
  final String id;
  final String? email;

  // Všechna pole jsou final, třída je neměnná; @immutable z Flutteru se
  // v doméně nepoužívá, aby nezávisela na frameworku.
  //
  // Stejný uživatel po obnovení tokenu je pořád stejný uživatel — díky
  // porovnání podle ID se providery závislé na něm znovu nenačítají.
  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  bool operator ==(Object other) =>
      other is AppUser && other.id == id && other.email == email;

  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  int get hashCode => Object.hash(id, email);
}

/// Výsledek registrace.
enum SignUpResult {
  /// Účet vznikl a uživatel je rovnou přihlášený.
  signedIn,

  /// Účet vznikl, ale nejdřív musí potvrdit e-mail.
  confirmationRequired,
}
