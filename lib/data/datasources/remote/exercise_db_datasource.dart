import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../../../core/errors/failures.dart';
import '../../../core/network/request_throttle.dart';
import '../../models/exercise_model.dart';
import '../local/isar_local_datasource.dart';
import '../local/isar_schemas.dart';

/// ExerciseDB V1 API data source (oss.exercisedb.dev).
class ExerciseDbDataSource {
  ExerciseDbDataSource({
    Dio? dio,
    IsarLocalDataSource? localDataSource,
    RequestThrottle? throttle,
  })  : _dio = dio ?? Dio(),
        _local = localDataSource,
        _throttle = throttle ?? RequestThrottle();

  static const baseUrl = 'https://oss.exercisedb.dev/api/v1';
  static const _cacheVersion = 'v3';

  final Dio _dio;
  final IsarLocalDataSource? _local;
  final RequestThrottle _throttle;

  Map<String, String> get _headers {
    final apiKey = dotenv.env['EXERCISEDB_API_KEY'];
    if (apiKey != null && apiKey.isNotEmpty) {
      return {'X-API-Key': apiKey};
    }
    return {};
  }

  String _cacheKey({
    String? query,
    String? bodyPart,
    String? targetMuscle,
    String? after,
  }) {
    return '${_cacheVersion}_exercises_${query ?? ''}_${bodyPart ?? ''}_${targetMuscle ?? ''}_${after ?? ''}';
  }

  Future<ExercisePageModel> fetchExercises({
    String? query,
    String? bodyPart,
    String? targetMuscle,
    String? after,
    int limit = 25,
  }) async {
    final cacheKey = _cacheKey(
      query: query,
      bodyPart: bodyPart,
      targetMuscle: targetMuscle,
      after: after,
    );

    if (_local != null) {
      final cached = await _local.getCachedExerciseList(cacheKey);
      if (cached != null && await _local.isCacheValid(cached.cachedAt)) {
        final json = jsonDecode(cached.jsonData) as Map<String, dynamic>;
        return ExercisePageModel.fromApiJson(json);
      }
    }

    try {
      return await _throttle.run(() async {
        final params = <String, dynamic>{
          'limit': limit.clamp(1, 25),
          if (query != null && query.trim().isNotEmpty) 'name': query.trim(),
          if (bodyPart != null && bodyPart.isNotEmpty) 'bodyParts': bodyPart,
          if (targetMuscle != null && targetMuscle.isNotEmpty)
            'targetMuscles': targetMuscle,
          if (after != null) 'after': after,
        };

        final response = await _dio.get<Map<String, dynamic>>(
          '$baseUrl/exercises',
          queryParameters: params,
          options: Options(headers: _headers),
        );

        if (response.statusCode != 200 || response.data == null) {
          throw ServerFailure('API returned ${response.statusCode}');
        }

        final data = response.data!;
        if (data['success'] != true) {
          throw ServerFailure('Failed to load exercises');
        }

        final page = ExercisePageModel.fromApiJson(data);

        if (_local != null) {
          await _local.cacheExerciseList(cacheKey, jsonEncode(data));
          for (final exercise in page.exercises) {
            await _local.cacheExercise(
              CachedExerciseEntity()
                ..exerciseId = exercise.id
                ..name = exercise.name
                ..gifUrl = exercise.gifUrl
                ..bodyParts = exercise.bodyParts
                ..equipments = exercise.equipments
                ..targetMuscles = exercise.targetMuscles
                ..secondaryMuscles = exercise.secondaryMuscles
                ..instructions = exercise.instructions
                ..cachedAt = DateTime.now(),
            );
          }
        }

        return page;
      });
    } on DioException {
      if (_local != null) {
        final cached = await _local.getCachedExerciseList(cacheKey);
        if (cached != null) {
          final json = jsonDecode(cached.jsonData) as Map<String, dynamic>;
          return ExercisePageModel.fromApiJson(json);
        }
      }
      throw const ServerFailure('Network error loading exercises');
    }
  }

  Future<ExerciseModel?> getExerciseById(String id) async {
    if (_local != null) {
      final cached = await _local.getCachedExercise(id);
      if (cached != null && await _local.isCacheValid(cached.cachedAt)) {
        return ExerciseModel(
          id: cached.exerciseId,
          name: cached.name,
          gifUrl: cached.gifUrl,
          bodyParts: cached.bodyParts,
          equipments: cached.equipments,
          targetMuscles: cached.targetMuscles,
          secondaryMuscles: cached.secondaryMuscles,
          instructions: cached.instructions,
        );
      }
    }

    try {
      return await _throttle.run(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '$baseUrl/exercises/$id',
          options: Options(headers: _headers),
        );

        if (response.statusCode != 200 || response.data == null) {
          return null;
        }

        final data = response.data!;
        if (data['success'] != true) return null;

        final exerciseJson = data['data'] as Map<String, dynamic>?;
        if (exerciseJson == null) return null;

        final exercise = ExerciseModel.fromApiJson(exerciseJson);

        if (_local != null) {
          await _local.cacheExercise(
            CachedExerciseEntity()
              ..exerciseId = exercise.id
              ..name = exercise.name
              ..gifUrl = exercise.gifUrl
              ..bodyParts = exercise.bodyParts
              ..equipments = exercise.equipments
              ..targetMuscles = exercise.targetMuscles
              ..secondaryMuscles = exercise.secondaryMuscles
              ..instructions = exercise.instructions
              ..cachedAt = DateTime.now(),
          );
        }

        return exercise;
      });
    } on DioException {
      return null;
    }
  }

  Future<List<String>> getBodyPartList() async {
    const cacheKey = '${_cacheVersion}_bodyparts';

    if (_local != null) {
      final cached = await _local.getCachedExerciseList(cacheKey);
      if (cached != null && await _local.isCacheValid(cached.cachedAt)) {
        final list = jsonDecode(cached.jsonData) as List<dynamic>;
        return list.map((e) => e.toString()).toList();
      }
    }

    try {
      return await _throttle.run(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '$baseUrl/bodyparts',
          options: Options(headers: _headers),
        );

        if (response.statusCode != 200 || response.data == null) {
          throw const ServerFailure('Failed to load body parts');
        }

        final data = response.data!;
        final items = data['data'] as List<dynamic>? ?? [];
        final parts = items
            .map((e) => (e as Map<String, dynamic>)['name'] as String)
            .toList();

        if (_local != null) {
          await _local.cacheExerciseList(cacheKey, jsonEncode(parts));
        }

        return parts;
      });
    } on DioException {
      throw const ServerFailure('Network error loading body parts');
    }
  }

  Future<List<String>> getMuscleList() async {
    const cacheKey = '${_cacheVersion}_muscles';

    if (_local != null) {
      final cached = await _local.getCachedExerciseList(cacheKey);
      if (cached != null && await _local.isCacheValid(cached.cachedAt)) {
        final list = jsonDecode(cached.jsonData) as List<dynamic>;
        return list.map((e) => e.toString()).toList();
      }
    }

    try {
      return await _throttle.run(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '$baseUrl/muscles',
          options: Options(headers: _headers),
        );

        if (response.statusCode != 200 || response.data == null) {
          throw const ServerFailure('Failed to load muscles');
        }

        final data = response.data!;
        final items = data['data'] as List<dynamic>? ?? [];
        final muscles = items
            .map((e) => (e as Map<String, dynamic>)['name'] as String)
            .toList()
          ..sort();

        if (_local != null) {
          await _local.cacheExerciseList(cacheKey, jsonEncode(muscles));
        }

        return muscles;
      });
    } on DioException {
      throw const ServerFailure('Network error loading muscles');
    }
  }
}
