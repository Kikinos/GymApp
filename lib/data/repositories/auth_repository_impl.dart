import 'package:gym_log/data/datasources/supabase/supabase_auth_datasource.dart';
import 'package:gym_log/domain/entities/app_user.dart';
import 'package:gym_log/domain/repositories/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Auth repository implementation using Supabase.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._dataSource);

  final SupabaseAuthDataSource _dataSource;

  @override
  Stream<AppUser?> get userChanges => _dataSource.authStateChanges
      .map((state) => _toAppUser(state.session?.user));

  @override
  AppUser? get currentUser => _toAppUser(_dataSource.currentUser);

  static AppUser? _toAppUser(User? user) =>
      user == null ? null : AppUser(id: user.id, email: user.email);

  @override
  bool get isAuthenticated => currentUser != null;

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _dataSource.signInWithEmail(email: email, password: password);
  }

  @override
  Future<SignUpResult> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _dataSource.signUpWithEmail(
      email: email,
      password: password,
    );
    // Se zapnutým potvrzováním e-mailu Supabase relaci nevrátí.
    return response.session == null
        ? SignUpResult.confirmationRequired
        : SignUpResult.signedIn;
  }

  @override
  Future<void> signOut() => _dataSource.signOut();

  @override
  Future<void> deleteAccount() => _dataSource.deleteAccount();
}
