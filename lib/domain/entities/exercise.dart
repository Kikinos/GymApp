/// Exercise from ExerciseDB catalog.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.gifUrl,
    this.bodyParts = const [],
    this.equipments = const [],
    this.targetMuscles = const [],
    this.secondaryMuscles = const [],
    this.instructions = const [],
  });

  final String id;
  final String name;
  final String gifUrl;
  final List<String> bodyParts;
  final List<String> equipments;
  final List<String> targetMuscles;
  final List<String> secondaryMuscles;
  final List<String> instructions;
}

/// Paginated exercise list result.
class ExercisePage {
  const ExercisePage({
    required this.exercises,
    required this.total,
    required this.hasNextPage,
    this.nextCursor,
  });

  final List<Exercise> exercises;
  final int total;
  final bool hasNextPage;
  final String? nextCursor;
}
