import 'package:gym_log/domain/entities/exercise.dart';

/// Exercise data model from ExerciseDB API.
class ExerciseModel {
  const ExerciseModel({
    required this.id,
    required this.name,
    required this.gifUrl,
    this.bodyParts = const [],
    this.equipments = const [],
    this.targetMuscles = const [],
    this.secondaryMuscles = const [],
    this.instructions = const [],
  });

  factory ExerciseModel.fromApiJson(Map<String, dynamic> json) {
    return ExerciseModel(
      id: json['exerciseId'] as String,
      name: _capitalizeWords(json['name'] as String),
      gifUrl: json['gifUrl'] as String,
      bodyParts: _stringList(json['bodyParts']),
      equipments: _stringList(json['equipments']),
      targetMuscles: _stringList(json['targetMuscles']),
      secondaryMuscles: _stringList(json['secondaryMuscles']),
      instructions: _stringList(json['instructions']),
    );
  }

  final String id;
  final String name;
  final String gifUrl;
  final List<String> bodyParts;
  final List<String> equipments;
  final List<String> targetMuscles;
  final List<String> secondaryMuscles;
  final List<String> instructions;

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value.map((e) => e.toString()).toList();
  }

  static String _capitalizeWords(String input) {
    if (input.isEmpty) return input;
    return input.split(' ').map((w) {
      if (w.isEmpty) return w;
      return '${w[0].toUpperCase()}${w.substring(1)}';
    }).join(' ');
  }

  Exercise toEntity() => Exercise(
        id: id,
        name: name,
        gifUrl: gifUrl,
        bodyParts: bodyParts,
        equipments: equipments,
        targetMuscles: targetMuscles,
        secondaryMuscles: secondaryMuscles,
        instructions: instructions,
      );
}

/// Paginated exercise page model.
class ExercisePageModel {
  const ExercisePageModel({
    required this.exercises,
    required this.total,
    required this.hasNextPage,
    this.nextCursor,
  });

  factory ExercisePageModel.fromApiJson(Map<String, dynamic> json) {
    final meta = json['meta'] as Map<String, dynamic>? ?? {};
    final data = json['data'] as List<dynamic>? ?? [];
    return ExercisePageModel(
      exercises: data
          .map((e) => ExerciseModel.fromApiJson(e as Map<String, dynamic>))
          .toList(),
      total: (meta['total'] as num?)?.toInt() ?? data.length,
      hasNextPage: meta['hasNextPage'] as bool? ?? false,
      nextCursor: meta['nextCursor'] as String?,
    );
  }

  final List<ExerciseModel> exercises;
  final int total;
  final bool hasNextPage;
  final String? nextCursor;

  ExercisePageModel copyWith({
    List<ExerciseModel>? exercises,
    int? total,
    bool? hasNextPage,
    String? nextCursor,
  }) {
    return ExercisePageModel(
      exercises: exercises ?? this.exercises,
      total: total ?? this.total,
      hasNextPage: hasNextPage ?? this.hasNextPage,
      nextCursor: nextCursor ?? this.nextCursor,
    );
  }

  ExercisePage toEntity() => ExercisePage(
        exercises: exercises.map((e) => e.toEntity()).toList(),
        total: total,
        hasNextPage: hasNextPage,
        nextCursor: nextCursor,
      );
}
