import 'package:gym_log/domain/entities/app_user.dart';

/// Přihlášení a registrace (implementace: Supabase Auth).
abstract class AuthRepository {
  /// Přihlášený uživatel při každé změně (přihlášení, odhlášení, obnovení
  /// relace); `null` = nikdo není přihlášený.
  Stream<AppUser?> get userChanges;
  AppUser? get currentUser;
  bool get isAuthenticated;

  Future<void> signInWithEmail({
    required String email,
    required String password,
  });
  Future<SignUpResult> signUpWithEmail({
    required String email,
    required String password,
  });
  Future<void> signOut();

  /// Smaže účet přihlášeného uživatele i všechna jeho data na serveru
  /// a ukončí relaci. Vyžaduje připojení.
  Future<void> deleteAccount();
}
