import '../entities/active_workout.dart';
import '../entities/profile.dart';

/// Profile repository interface.
abstract class ProfileRepository {
  Future<Profile?> getProfile(String userId);
  Future<Profile> updateUsername({required String userId, required String username});
  Future<bool> isUsernameAvailable(String username, {required String userId});
  Future<ProfileStats> getProfileStats(String userId);
}
