import '../../domain/entities/active_workout.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/supabase/supabase_auth_datasource.dart';

/// Profile repository implementation.
class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._dataSource);

  final SupabaseProfileDataSource _dataSource;

  @override
  Future<Profile?> getProfile(String userId) async {
    final model = await _dataSource.getProfile(userId);
    return model?.toEntity();
  }

  @override
  Future<Profile> updateUsername({
    required String userId,
    required String username,
  }) async {
    final model = await _dataSource.updateUsername(
      userId: userId,
      username: username,
    );
    return model.toEntity();
  }

  @override
  Future<bool> isUsernameAvailable(String username, {required String userId}) =>
      _dataSource.isUsernameAvailable(username, userId: userId);

  @override
  Future<ProfileStats> getProfileStats(String userId) async {
    final stats = await _dataSource.getProfileStats(userId);
    return ProfileStats(
      totalWorkouts: stats['totalWorkouts'] as int? ?? 0,
      totalDurationSeconds: stats['totalDurationSeconds'] as int? ?? 0,
      favoriteExerciseName: stats['favoriteExerciseName'] as String?,
    );
  }
}
