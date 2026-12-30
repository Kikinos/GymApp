import 'package:gym_log/data/datasources/remote/exercise_db_datasource.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/repositories/exercise_repository.dart';

/// Exercise catalog repository implementation.
class ExerciseRepositoryImpl implements ExerciseRepository {
  ExerciseRepositoryImpl(this._dataSource);

  final ExerciseDbDataSource _dataSource;

  @override
  Future<ExercisePage> listExercises({
    String? query,
    String? bodyPart,
    String? targetMuscle,
    String? after,
    int limit = 25,
  }) async {
    final page = await _dataSource.fetchExercises(
      query: query,
      bodyPart: bodyPart,
      targetMuscle: targetMuscle,
      after: after,
      limit: limit,
    );
    return page.toEntity();
  }

  @override
  Future<Exercise?> getExerciseById(String id) async {
    final model = await _dataSource.getExerciseById(id);
    return model?.toEntity();
  }

  @override
  Future<List<String>> getBodyPartList() => _dataSource.getBodyPartList();

  @override
  Future<List<String>> getMuscleList() => _dataSource.getMuscleList();
}
