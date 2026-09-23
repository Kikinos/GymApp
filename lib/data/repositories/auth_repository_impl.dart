import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/session_preference.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/supabase/supabase_auth_datasource.dart';

/// Auth repository implementation using Supabase.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._dataSource);

  final SupabaseAuthDataSource _dataSource;

  @override
  Stream<AuthState> get authStateChanges => _dataSource.authStateChanges;

  @override
  User? get currentUser => _dataSource.currentUser;

  @override
  bool get isAuthenticated => currentUser != null;

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
    required bool staySignedIn,
  }) async {
    await _dataSource.signInWithEmail(email: email, password: password);
    await SessionPreference.setStaySignedIn(staySignedIn);
  }

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required bool staySignedIn,
  }) async {
    final response = await _dataSource.signUpWithEmail(
      email: email,
      password: password,
    );
    await SessionPreference.setStaySignedIn(staySignedIn);
    return response;
  }

  @override
  Future<void> signInWithMagicLink({
    required String email,
    required bool staySignedIn,
  }) async {
    await _dataSource.signInWithMagicLink(email: email);
    await SessionPreference.setStaySignedIn(staySignedIn);
  }

  @override
  Future<void> signOut() async {
    await SessionPreference.setStaySignedIn(false);
    await _dataSource.signOut();
  }
}
