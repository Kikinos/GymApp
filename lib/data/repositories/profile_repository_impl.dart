import 'package:gym_log/data/datasources/supabase/supabase_auth_datasource.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/profile.dart';
import 'package:gym_log/domain/repositories/profile_repository.dart';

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
  Future<ProfileStats> getProfileStats(String userId) async {
    // RPC počítá vždy za přihlášeného uživatele (auth.uid()), userId
    // zůstává v rozhraní kvůli konzistenci s ostatními metodami.
    final stats = await _dataSource.getProfileStats();
    return ProfileStats(
      totalWorkouts: (stats['total_workouts'] as num?)?.toInt() ?? 0,
      totalDurationSeconds:
          (stats['total_duration_seconds'] as num?)?.toInt() ?? 0,
      totalVolumeKg: (stats['total_volume_kg'] as num?)?.toDouble() ?? 0,
      personalRecordCount:
          (stats['personal_record_count'] as num?)?.toInt() ?? 0,
    );
  }
}
