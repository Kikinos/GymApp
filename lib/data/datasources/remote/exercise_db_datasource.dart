import 'dart:convert';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:gym_log/core/config/app_config.dart';
import 'package:gym_log/core/errors/failures.dart';
import 'package:gym_log/core/network/request_throttle.dart';
import 'package:gym_log/data/datasources/local/isar_local_datasource.dart';
import 'package:gym_log/data/datasources/local/local_records.dart';
import 'package:gym_log/data/models/exercise_model.dart';

/// ExerciseDB V1 API data source (oss.exercisedb.dev).
class ExerciseDbDataSource {
  ExerciseDbDataSource({
    Dio? dio,
    IsarLocalDataSource? localDataSource,
    RequestThrottle? throttle,
  })  : _dio = dio ?? Dio(_defaultOptions),
        _local = localDataSource,
        _throttle = throttle ?? RequestThrottle();

  static const baseUrl = 'https://oss.exercisedb.dev/api/v1';
  static const _cacheVersion = 'v3';

  /// Bez timeoutů by požadavek na pomalé nebo zaseklé síti visel do
  /// nekonečna a katalog by se jen točil. Po vypršení se použije cache.
  static final _defaultOptions = BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    sendTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
  );

  final Dio _dio;
  final IsarLocalDataSource? _local;
  final RequestThrottle _throttle;

  Map<String, String> get _headers {
    final apiKey = AppConfig.exerciseDbApiKey;
    if (apiKey.isNotEmpty) {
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
    return [
      '${_cacheVersion}_exercises',
      query ?? '',
      bodyPart ?? '',
      targetMuscle ?? '',
      after ?? '',
    ].join('_');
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
          throw const ServerFailure('Failed to load exercises');
        }

        final page = ExercisePageModel.fromApiJson(data);

        if (_local != null) {
          await _local.cacheExerciseList(cacheKey, jsonEncode(data));
          for (final exercise in page.exercises) {
            await _local.cacheExercise(
              CachedExerciseRecord(
                exerciseId: exercise.id,
                name: exercise.name,
                gifUrl: exercise.gifUrl,
                bodyParts: exercise.bodyParts,
                equipments: exercise.equipments,
                targetMuscles: exercise.targetMuscles,
                secondaryMuscles: exercise.secondaryMuscles,
                instructions: exercise.instructions,
                cachedAt: DateTime.now(),
              ),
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
    ExerciseModel? stale;
    if (_local != null) {
      final cached = await _local.getCachedExercise(id);
      if (cached != null) {
        final model = ExerciseModel(
          id: cached.exerciseId,
          name: cached.name,
          gifUrl: cached.gifUrl,
          bodyParts: cached.bodyParts,
          equipments: cached.equipments,
          targetMuscles: cached.targetMuscles,
          secondaryMuscles: cached.secondaryMuscles,
          instructions: cached.instructions,
        );
        if (await _local.isCacheValid(cached.cachedAt)) return model;
        // Prošlá kopie poslouží, když server není dostupný.
        stale = model;
      }
    }

    try {
      return await _throttle.run(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          // ID přichází i z adresy stránky — nesmí změnit cestu požadavku.
          '$baseUrl/exercises/${Uri.encodeComponent(id)}',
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
            CachedExerciseRecord(
              exerciseId: exercise.id,
              name: exercise.name,
              gifUrl: exercise.gifUrl,
              bodyParts: exercise.bodyParts,
              equipments: exercise.equipments,
              targetMuscles: exercise.targetMuscles,
              secondaryMuscles: exercise.secondaryMuscles,
              instructions: exercise.instructions,
              cachedAt: DateTime.now(),
            ),
          );
        }

        return exercise;
      });
    } catch (e, st) {
      developer.log('getExerciseById failed', error: e, stackTrace: st);
      if (stale != null) return stale;
      // Bez sítě a bez kopie: chyba (s možností zkusit znovu), ne
      // „Cvik nenalezen“.
      throw const ServerFailure('Network error loading exercise');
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
