import 'package:supabase_flutter/supabase_flutter.dart';

/// Authentication repository interface.
abstract class AuthRepository {
  Stream<AuthState> get authStateChanges;
  User? get currentUser;
  bool get isAuthenticated;

  Future<void> signInWithEmail({
    required String email,
    required String password,
    required bool staySignedIn,
  });
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required bool staySignedIn,
  });
  Future<void> signInWithMagicLink({
    required String email,
    required bool staySignedIn,
  });
  Future<void> signOut();
}
