import 'package:gym_log/domain/entities/exercise.dart';

/// Exercise catalog repository interface.
abstract class ExerciseRepository {
  Future<ExercisePage> listExercises({
    String? query,
    String? bodyPart,
    String? targetMuscle,
    String? after,
    int limit = 25,
  });

  Future<Exercise?> getExerciseById(String id);
  Future<List<String>> getBodyPartList();
  Future<List<String>> getMuscleList();
}
