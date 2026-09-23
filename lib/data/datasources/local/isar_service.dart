import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';

import 'isar_schemas.dart';

/// Opens and provides the Isar database instance.
class IsarService {
  IsarService._();
  static Isar? _instance;

  static Isar? get instanceOrNull {
    if (_instance != null && _instance!.isOpen) return _instance;
    return null;
  }

  static Future<Isar> get instance async {
    final current = instanceOrNull;
    if (current != null) return current;
    throw StateError('Isar not initialized. Call IsarService.init() first.');
  }

  static Future<Isar?> init(String directory) async {
    if (kIsWeb) return null;
    if (_instance != null && _instance!.isOpen) return _instance;
    _instance = await Isar.open(
      [
        CachedExerciseEntitySchema,
        CachedExerciseListEntitySchema,
        LocalRoutineEntitySchema,
        WorkoutDraftEntitySchema,
      ],
      directory: directory,
    );
    return _instance;
  }

  static Future<void> close() async {
    await _instance?.close();
    _instance = null;
  }
}
