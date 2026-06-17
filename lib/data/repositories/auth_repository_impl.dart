import 'package:supabase_flutter/supabase_flutter.dart';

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
  }) =>
      _dataSource.signInWithEmail(email: email, password: password);

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
  }) =>
      _dataSource.signUpWithEmail(email: email, password: password);

  @override
  Future<void> signInWithMagicLink({required String email}) =>
      _dataSource.signInWithMagicLink(email: email);

  @override
  Future<void> signOut() => _dataSource.signOut();
}
