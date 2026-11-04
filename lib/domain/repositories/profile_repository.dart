import '../entities/active_workout.dart';
import '../entities/profile.dart';

/// Profile repository interface.
abstract class ProfileRepository {
  Future<Profile?> getProfile(String userId);

  /// Nastaví jméno. Obsazené jméno (bez ohledu na velikost písmen)
  /// skončí `ValidationFailure` — unikátnost hlídá databáze.
  Future<Profile> updateUsername({
    required String userId,
    required String username,
  });
  Future<ProfileStats> getProfileStats(String userId);
}
