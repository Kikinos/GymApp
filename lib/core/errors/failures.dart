/// Application failure types.
///
/// Implementuje [Exception], aby se daly chytit i běžným `on Exception`.
sealed class Failure implements Exception {
  const Failure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Server or network related failure.
final class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Server error']);
}

/// Local cache or storage failure.
final class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Cache error']);
}

/// Authentication failure.
final class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Authentication error']);
}

/// Validation failure.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// Offline mode — not an error but informational.
final class OfflineFailure extends Failure {
  const OfflineFailure([super.message = 'Offline']);
}
