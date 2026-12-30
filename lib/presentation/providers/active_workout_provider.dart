import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/core/utils/one_rep_max.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/exercise_note_provider.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';
import 'package:uuid/uuid.dart';

/// Active workout state notifier.
class ActiveWorkoutNotifier extends StateNotifier<ActiveWorkoutState?> {
  ActiveWorkoutNotifier(this._ref) : super(null);

  final Ref _ref;
  Timer? _elapsedTimer;
  Timer? _restTimer;
  Timer? _autosaveTimer;
  final _uuid = const Uuid();

  /// Poznámky ke cvikům načtené ze serveru (ID cviku → text). Doplňují se
  /// z nich nově přidané a nahrazené cviky.
  Map<String, String> _notes = const {};

  /// Poznámky ze serveru se podařilo načíst. Dokud ne (start bez sítě),
  /// zkouší se to znovu při psaní poznámky — jinak by uživatel psal do
  /// prázdného pole a uložením přepsal poznámku, kterou neviděl.
  bool _notesLoaded = false;
  bool _notesLoading = false;

  /// Odložené ukládání poznámek — ukládá se až chvíli po dopsání,
  /// ne po každém písmenu.
  final Map<String, Timer> _noteSaveTimers = {};

  /// Odložená kontrola rekordu po úpravě odškrtnuté série (podle cviku);
  /// úprava přichází po každém napsaném znaku.
  final Map<String, Timer> _recordRecheckTimers = {};
  static const _noteSaveDelay = Duration(milliseconds: 800);

  /// Okamžik, od kterého stopky počítají, podle hodin zařízení.
  ///
  /// `startedAt` ze serveru se na něj použít nedá: dokud se časy ukládaly
  /// bez časové zóny, vracel se posunutý o 1–2 hodiny do budoucnosti
  /// a stopky stály na nule.
  DateTime _clockAnchor = DateTime.now();

  void init(ActiveWorkoutState initial) {
    state = initial;
    _clockAnchor =
        DateTime.now().subtract(Duration(seconds: initial.elapsedSeconds));
    _startElapsedTimer();
    _startAutosave();
    unawaited(_loadNotes());
    unawaited(_loadPreviousSets());
    // O notifikace (konec pauzy) se žádá až teď, kdy dávají smysl.
    unawaited(_ref.read(notificationServiceProvider).requestPermissions());
  }

  void restore(ActiveWorkoutState restored) {
    state = restored;
    // Po obnovení se má započítat i čas, kdy byla aplikace zavřená —
    // pokud je začátek tréninku věrohodný, počítá se od něj.
    final now = DateTime.now();
    final sinceStart = now.difference(restored.startedAt);
    final plausible =
        !sinceStart.isNegative && sinceStart < const Duration(hours: 12);
    _clockAnchor = plausible
        ? restored.startedAt
        : now.subtract(Duration(seconds: restored.elapsedSeconds));
    _startElapsedTimer();
    _startAutosave();
    unawaited(_loadNotes());
    _resumeRestTimer();
  }

  /// Po obnovení konceptu pokračuje pauza, která ještě neskončila.
  void _resumeRestTimer() {
    final rest = state?.restTimer;
    final endsAt = rest?.endsAt;
    if (rest == null || !rest.isRunning) return;
    // Koncept ze starší verze aplikace konec pauzy neznal.
    if (endsAt == null || restSecondsLeft(endsAt, DateTime.now()) == 0) {
      state = state!.copyWith(
        restTimer: rest.copyWith(secondsLeft: 0, isRunning: false),
      );
      return;
    }
    _runRest(endsAt, defaultDuration: rest.defaultDuration);
  }

  /// Doplní ke každé sérii, co uživatel cvičil minule (sloupec MINULE):
  /// N-tá série se porovná s N-tou sérií posledního tréninku cviku.
  /// Bez sítě sloupec zůstane prázdný.
  Future<void> _loadPreviousSets() async {
    final current = state;
    if (current == null) return;
    final useLbs =
        (_ref.read(settingsProvider).value ?? const AppSettings()).useLbs;
    try {
      final repo = await _ref.read(workoutRepositoryProvider.future);
      final previous = <String, List<LoggedSet>>{};
      await Future.wait(
        current.exercises.map((e) => e.exerciseId).toSet().map((id) async {
          final history = await repo.getExerciseHistory(id, limit: 1);
          if (history.isNotEmpty) previous[id] = history.first.exercise.sets;
        }),
      );
      if (!mounted || state == null || previous.isEmpty) return;
      state = state!.copyWith(
        exercises: [
          for (final e in state!.exercises)
            _withPreviousSets(e, previous[e.exerciseId], useLbs: useLbs),
        ],
      );
    } catch (e, st) {
      developer.log('loading previous sets failed', error: e, stackTrace: st);
    }
  }

  static ActiveExercise _withPreviousSets(
    ActiveExercise exercise,
    List<LoggedSet>? previous, {
    required bool useLbs,
  }) {
    if (previous == null || previous.isEmpty) return exercise;
    return exercise.copyWith(
      sets: [
        for (final (i, s) in exercise.sets.indexed)
          i < previous.length
              ? s.copyWith(
                  previousBest: formatPreviousSet(
                    weight: previous[i].weight,
                    reps: previous[i].reps,
                    useLbs: useLbs,
                  ),
                )
              : s,
      ],
    );
  }

  /// Načte poznámky ke cvikům a doplní je do tréninku.
  ///
  /// Neuložené úpravy z tohoto tréninku ([ActiveExercise.noteDirty]) mají
  /// přednost před verzí ze serveru. Bez sítě zůstanou poznámky prázdné.
  Future<void> _loadNotes() async {
    _notesLoading = true;
    try {
      final notes = await _ref.read(exerciseNoteRepositoryProvider).getNotes();
      if (!mounted || state == null) return;
      // Rozepsané poznámky z tohoto tréninku mají přednost.
      _notes = {
        ...notes,
        for (final e in state!.exercises)
          if (e.noteDirty) e.exerciseId: e.note ?? '',
      };
      _notesLoaded = true;
      state = state!.copyWith(
        exercises: [
          for (final e in state!.exercises)
            e.noteDirty ? e : e.copyWith(note: notes[e.exerciseId] ?? ''),
        ],
      );
    } catch (e, st) {
      developer.log('loading exercise notes failed', error: e, stackTrace: st);
    } finally {
      _notesLoading = false;
    }
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state;
      if (current == null) return;
      // Čas se počítá od kotvy, ne přičítáním sekund. Systém časovač
      // v pozadí pozastaví, takže inkrementy by se ztrácely a hodinový
      // trénink by se uložil jako pár minut.
      final elapsed = DateTime.now().difference(_clockAnchor).inSeconds;
      state = current.copyWith(elapsedSeconds: elapsed < 0 ? 0 : elapsed);
    });
  }

  void _startAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _saveDraft();
    });
  }

  /// Poslední rozběhnuté ukládání konceptu. [discard] na něj počká, aby
  /// zápis, který doběhne pozdě, nevrátil zahozený trénink zpátky.
  Future<void>? _pendingDraftSave;

  Future<void> _saveDraft() async {
    if (state == null) return;
    final saveDraft = await _ref.read(saveWorkoutDraftProvider.future);
    // Po await mohl být notifier zrušený nebo trénink ukončený.
    if (!mounted) return;
    final current = state;
    if (current == null) return;
    final save = saveDraft(current);
    _pendingDraftSave = save;
    await save;
  }

  void toggleExerciseExpanded(int index) {
    if (state == null) return;
    final exercises = [...state!.exercises];
    exercises[index] = exercises[index].copyWith(
      isExpanded: !exercises[index].isExpanded,
    );
    state = state!.copyWith(exercises: exercises);
  }

  /// Změní opakování nebo váhu série; [clearWeight] ji nastaví bez váhy.
  ///
  /// U už odškrtnuté série se rekord přepočítá — snížená váha rekordem být
  /// přestane, zvýšená se jím může stát.
  void updateSet({
    required int exerciseIndex,
    required int setIndex,
    int? reps,
    double? weight,
    bool clearWeight = false,
  }) {
    if (state == null) return;
    final exercises = [...state!.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    final before = sets[setIndex];
    final after = before.copyWith(
      reps: reps,
      weight: weight,
      clearWeight: clearWeight,
    );
    sets[setIndex] = after;
    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = state!.copyWith(exercises: exercises);

    final changed = before.reps != after.reps || before.weight != after.weight;
    if (before.isCompleted && changed) {
      final exerciseId = exercises[exerciseIndex].exerciseId;
      _recordRecheckTimers[exerciseId]?.cancel();
      _recordRecheckTimers[exerciseId] = Timer(
        const Duration(milliseconds: 700),
        () => unawaited(recheckRecord(exerciseId)),
      );
    }
  }

  /// Znovu určí rekordní sérii cviku v tréninku: nejlepší odškrtnutá série,
  /// pokud překoná uložený rekord. Ostatním sériím cviku příznak smaže.
  Future<void> recheckRecord(String exerciseId) async {
    _recordRecheckTimers.remove(exerciseId)?.cancel();
    final user = _ref.read(currentUserProvider);
    if (user == null || state == null) return;
    try {
      final repo = await _ref.read(workoutRepositoryProvider.future);
      final pr = await repo.getPersonalRecord(user.id, exerciseId);
      final checker = _ref.read(checkPersonalRecordProvider);
      final latest = state;
      if (latest == null) return;

      LoggedSet toLogged(ActiveSet s) => LoggedSet(
            id: s.id,
            setNumber: s.setNumber,
            reps: s.reps,
            weight: s.weight,
          );
      PersonalRecord asRecord(ActiveSet s, String name) => PersonalRecord(
            id: s.id,
            userId: user.id,
            exerciseId: exerciseId,
            exerciseName: name,
            achievedAt: DateTime.now(),
            weight: s.weight,
            reps: s.reps,
            estimated1rm: estimatedOneRepMax(s.weight, s.reps),
          );

      ActiveSet? best;
      var name = '';
      for (final e in latest.exercises) {
        if (e.exerciseId != exerciseId) continue;
        name = e.exerciseName;
        for (final s in e.sets) {
          if (!s.isCompleted) continue;
          if (best == null ||
              checker(set: toLogged(s), currentPr: asRecord(best, name))) {
            best = s;
          }
        }
      }
      final winner = best != null && checker(set: toLogged(best), currentPr: pr)
          ? best.id
          : null;

      final current = state;
      if (current == null) return;
      final exerciseSetIds = {
        for (final e in current.exercises)
          if (e.exerciseId == exerciseId)
            for (final s in e.sets) s.id,
      };
      state = current.copyWith(
        exercises: [
          for (final e in current.exercises)
            e.exerciseId != exerciseId
                ? e
                : e.copyWith(
                    sets: [
                      for (final s in e.sets)
                        s.copyWith(isNewPr: s.isCompleted && s.id == winner),
                    ],
                  ),
        ],
        newPrSetIds: {
          ...current.newPrSetIds.difference(exerciseSetIds),
          if (winner != null) winner,
        },
      );
      unawaited(_saveDraft());
    } catch (e, st) {
      // Bez sítě se rekord nepřepočítá; zůstane poslední známý stav.
      developer.log('PR recheck failed', error: e, stackTrace: st);
    }
  }

  Future<void> completeSet({
    required int exerciseIndex,
    required int setIndex,
  }) async {
    if (state == null) return;
    final set = state!.exercises[exerciseIndex].sets[setIndex];

    if (set.isCompleted) {
      // Odškrtnutí zpět musí smazat i příznak rekordu, jinak souhrn
      // tréninku hlásí PR za sérii, která nakonec nebyla dokončena.
      _updateSet(exerciseIndex, setIndex, (s) => s.markUncompleted());
      state = state!.copyWith(
        newPrSetIds: {...state!.newPrSetIds}..remove(set.id),
      );
      unawaited(_saveDraft());
      return;
    }

    // Série se odškrtne hned. Dotaz na rekord jde na síť a nesmí tenhle
    // zápis blokovat — offline by jinak klepnutí nedělalo vůbec nic.
    unawaited(HapticFeedback.lightImpact());
    _updateSet(
      exerciseIndex,
      setIndex,
      (s) => s.markCompleted(DateTime.now()),
    );
    _startRestTimer();
    unawaited(_saveDraft());

    await _markIfPersonalRecord(exerciseIndex, setIndex, set);
  }

  /// Přepíše jednu sérii vždy nad aktuálním stavem.
  ///
  /// Mutace přes kopii pořízenou před `await` by přepsala změny, které mezitím
  /// stihl udělat uživatel nebo jiná odpověď ze serveru.
  void _updateSet(
    int exerciseIndex,
    int setIndex,
    ActiveSet Function(ActiveSet set) transform,
  ) {
    final current = state;
    if (current == null) return;
    if (exerciseIndex >= current.exercises.length) return;

    final exercises = [...current.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    if (setIndex >= sets.length) return;

    sets[setIndex] = transform(sets[setIndex]);
    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = current.copyWith(exercises: exercises);
  }

  Future<void> _markIfPersonalRecord(
    int exerciseIndex,
    int setIndex,
    ActiveSet set,
  ) async {
    final user = _ref.read(currentUserProvider);
    final current = state;
    if (user == null || current == null) return;
    if (exerciseIndex >= current.exercises.length) return;

    final exercise = current.exercises[exerciseIndex];
    try {
      final repo = await _ref.read(workoutRepositoryProvider.future);
      final pr = await repo.getPersonalRecord(user.id, exercise.exerciseId);
      final checker = _ref.read(checkPersonalRecordProvider);
      final loggedSet = LoggedSet(
        id: set.id,
        setNumber: set.setNumber,
        reps: set.reps,
        weight: set.weight,
      );
      if (!checker(set: loggedSet, currentPr: pr)) return;

      // Rekord na cvik padá v tréninku jen jednou (jako v databázi):
      // série musí překonat i ostatní dokončené série téhož cviku.
      // Jinak by u prvního tréninku cviku byla rekordem každá série.
      final latest = state;
      if (latest == null) return;
      final others = [
        for (final e in latest.exercises)
          if (e.exerciseId == exercise.exerciseId)
            for (final s in e.sets)
              if (s.isCompleted && s.id != set.id) s,
      ];
      for (final other in others) {
        final asRecord = PersonalRecord(
          id: other.id,
          userId: user.id,
          exerciseId: exercise.exerciseId,
          exerciseName: exercise.exerciseName,
          achievedAt: DateTime.now(),
          weight: other.weight,
          reps: other.reps,
          estimated1rm: estimatedOneRepMax(other.weight, other.reps),
        );
        if (!checker(set: loggedSet, currentPr: asRecord)) return;
      }

      // Během dotazu mohl uživatel cviky přeřadit, nahradit nebo sérii
      // odebrat — série se proto hledá podle ID, ne podle pozice.
      final marked = _updateSetById(
        set.id,
        expectedExerciseId: exercise.exerciseId,
        (s) => s.isCompleted ? s.copyWith(isNewPr: true) : s,
      );
      if (!marked || state == null) return;
      unawaited(HapticFeedback.heavyImpact());
      // Dřívější rekordní série téhož cviku už rekordem není.
      final superseded = others.map((s) => s.id).toSet();
      state = state!.copyWith(
        exercises: [
          for (final e in state!.exercises)
            e.exerciseId != exercise.exerciseId
                ? e
                : e.copyWith(
                    sets: [
                      for (final s in e.sets)
                        superseded.contains(s.id) && s.isNewPr
                            ? s.copyWith(isNewPr: false)
                            : s,
                    ],
                  ),
        ],
        newPrSetIds: {
          ...state!.newPrSetIds.difference(superseded),
          set.id,
        },
      );
      unawaited(_saveDraft());
    } catch (e, st) {
      // Bez sítě se rekord nezjistí. Série ale zůstává odškrtnutá.
      developer.log('PR check failed', error: e, stackTrace: st);
    }
  }

  /// Přepíše sérii podle ID. Vrací false, když série v tréninku už není
  /// nebo patří k jinému cviku, než se čekalo (cvik byl nahrazen).
  bool _updateSetById(
    String setId,
    ActiveSet Function(ActiveSet set) transform, {
    required String expectedExerciseId,
  }) {
    final current = state;
    if (current == null) return false;
    for (final (e, exercise) in current.exercises.indexed) {
      final s = exercise.sets.indexWhere((set) => set.id == setId);
      if (s == -1) continue;
      if (exercise.exerciseId != expectedExerciseId) return false;
      final updated = transform(exercise.sets[s]);
      if (!updated.isCompleted) return false;
      _updateSet(e, s, (_) => updated);
      return true;
    }
    return false;
  }

  void addSet(int exerciseIndex) {
    if (state == null) return;
    final exercises = [...state!.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    final lastSet = sets.isNotEmpty ? sets.last : null;
    sets.add(
      ActiveSet(
        id: _uuid.v4(),
        setNumber: sets.length + 1,
        reps: lastSet?.reps ?? 10,
        weight: lastSet?.weight,
      ),
    );
    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = state!.copyWith(exercises: exercises);
    _saveDraft();
  }

  /// Odebere sérii. Zbylé série se přečíslují 1, 2, 3…
  void removeSet(int exerciseIndex, int setIndex) {
    final current = state;
    if (current == null || exerciseIndex >= current.exercises.length) return;
    final exercise = current.exercises[exerciseIndex];
    if (setIndex >= exercise.sets.length) return;

    final removed = exercise.sets[setIndex];
    final sets = [...exercise.sets]..removeAt(setIndex);
    final exercises = [...current.exercises];
    exercises[exerciseIndex] = exercise.copyWith(sets: _renumber(sets));
    state = current.copyWith(
      exercises: exercises,
      newPrSetIds: {...current.newPrSetIds}..remove(removed.id),
    );
    _saveDraft();
  }

  /// Přesune cvik z [oldIndex] na [newIndex] (index v seznamu po vyjmutí).
  void moveExercise(int oldIndex, int newIndex) {
    final current = state;
    if (current == null) return;
    final length = current.exercises.length;
    if (oldIndex < 0 || oldIndex >= length) return;
    final target = newIndex.clamp(0, length - 1);
    if (target == oldIndex) return;

    final exercises = [...current.exercises];
    final moved = exercises.removeAt(oldIndex);
    exercises.insert(target, moved);
    state = current.copyWith(exercises: exercises);
    _saveDraft();
  }

  /// Nahradí cvik jiným z katalogu.
  ///
  /// Série (počet, váhy, opakování) zůstanou jako předvyplněný plán, ale
  /// odškrtnutí se zruší — patřilo k původnímu cviku.
  void replaceExercise(int index, Exercise replacement) {
    final current = state;
    if (current == null || index >= current.exercises.length) return;
    final exercise = current.exercises[index];
    final setIds = exercise.sets.map((s) => s.id).toSet();

    final exercises = [...current.exercises];
    exercises[index] = ActiveExercise(
      id: exercise.id,
      exerciseId: replacement.id,
      exerciseName: replacement.name,
      exerciseGifUrl: replacement.gifUrl,
      // Poznámka patří ke cviku — nový cvik má svou vlastní.
      note: _noteFor(replacement.id),
      isExpanded: exercise.isExpanded,
      sets: [
        for (final set in exercise.sets)
          ActiveSet(
            id: set.id,
            setNumber: set.setNumber,
            reps: set.reps,
            weight: set.weight,
          ),
      ],
    );
    state = current.copyWith(
      exercises: exercises,
      newPrSetIds: current.newPrSetIds.difference(setIds),
    );
    _saveDraft();
  }

  /// Odebere cvik z tréninku i s jeho sériemi.
  void removeExercise(int index) {
    final current = state;
    if (current == null || index >= current.exercises.length) return;
    final setIds = current.exercises[index].sets.map((s) => s.id).toSet();
    final exercises = [...current.exercises]..removeAt(index);
    state = current.copyWith(
      exercises: exercises,
      newPrSetIds: current.newPrSetIds.difference(setIds),
      currentExerciseIndex: exercises.isEmpty
          ? 0
          : current.currentExerciseIndex.clamp(0, exercises.length - 1),
    );
    _saveDraft();
  }

  /// Přidá cvik z katalogu na konec tréninku s jednou sérií.
  void addExercise(Exercise exercise) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(
      exercises: [
        ...current.exercises,
        ActiveExercise(
          id: _uuid.v4(),
          exerciseId: exercise.id,
          exerciseName: exercise.name,
          exerciseGifUrl: exercise.gifUrl,
          note: _noteFor(exercise.id),
          isExpanded: true,
          sets: [ActiveSet(id: _uuid.v4(), setNumber: 1, reps: 10)],
        ),
      ],
    );
    _saveDraft();
  }

  /// Poznámka ke cviku podle posledního známého stavu (i neuloženého).
  String? _noteFor(String exerciseId) {
    for (final e in state?.exercises ?? const <ActiveExercise>[]) {
      if (e.exerciseId == exerciseId && e.note != null) return e.note;
    }
    return _notes[exerciseId];
  }

  /// Přepíše poznámku ke cviku podle textového pole pod cvikem.
  ///
  /// Poznámka je jedna na cvik, takže se změní u všech jeho výskytů
  /// v tréninku. Na server se uloží chvíli po dopsání.
  void setExerciseNote(int index, String note) {
    if (!_notesLoaded && !_notesLoading) unawaited(_loadNotes());
    final current = state;
    if (current == null || index >= current.exercises.length) return;
    final exerciseId = current.exercises[index].exerciseId;
    _notes = {..._notes, exerciseId: note};
    state = current.copyWith(
      exercises: [
        for (final e in current.exercises)
          e.exerciseId == exerciseId
              ? e.copyWith(note: note, noteDirty: true)
              : e,
      ],
    );
    _saveDraft();

    _noteSaveTimers[exerciseId]?.cancel();
    _noteSaveTimers[exerciseId] =
        Timer(_noteSaveDelay, () => _saveNote(exerciseId));
  }

  /// Poznámku upravil jiný screen (detail cviku), který ji už uložil sám.
  void applySavedNote(String exerciseId, String note) {
    _notes = {..._notes, exerciseId: note};
    final current = state;
    if (current == null) return;
    state = current.copyWith(
      exercises: [
        for (final e in current.exercises)
          e.exerciseId == exerciseId
              ? e.copyWith(note: note, noteDirty: false)
              : e,
      ],
    );
  }

  Future<void> _saveNote(String exerciseId) async {
    _noteSaveTimers.remove(exerciseId)?.cancel();
    final note = _noteFor(exerciseId);
    if (note == null) return;
    try {
      await _ref
          .read(exerciseNoteRepositoryProvider)
          .saveNote(exerciseId, note);
      if (!mounted) return;
      _ref.invalidate(exerciseNotesProvider);
      if (state == null) return;
      // Jen pokud se mezitím nepsalo dál — jinak zůstává k uložení.
      state = state!.copyWith(
        exercises: [
          for (final e in state!.exercises)
            e.exerciseId == exerciseId && e.note == note
                ? e.copyWith(noteDirty: false)
                : e,
        ],
      );
    } catch (e, st) {
      // Bez sítě zůstane poznámka označená k uložení (i v konceptu)
      // a uloží se při dokončení tréninku.
      developer.log('saving exercise note failed', error: e, stackTrace: st);
    }
  }

  /// Uloží všechny dosud neuložené poznámky (při dokončení tréninku).
  Future<void> flushNotes() async {
    final dirty = {
      for (final e in state?.exercises ?? const <ActiveExercise>[])
        if (e.noteDirty) e.exerciseId,
      ..._noteSaveTimers.keys,
    };
    for (final timer in _noteSaveTimers.values) {
      timer.cancel();
    }
    _noteSaveTimers.clear();
    await Future.wait(dirty.map(_saveNote));
  }

  static List<ActiveSet> _renumber(List<ActiveSet> sets) => [
        for (final (i, set) in sets.indexed) set.copyWith(setNumber: i + 1),
      ];

  void nextExercise() {
    // clamp(0, -1) u rutiny bez cviků vyhodí ArgumentError.
    if (state == null || state!.exercises.isEmpty) return;
    final next = (state!.currentExerciseIndex + 1).clamp(
      0,
      state!.exercises.length - 1,
    );
    state = state!.copyWith(currentExerciseIndex: next);
  }

  /// Nejdelší pauza, na kterou jde odpočet tlačítky prodloužit.
  static const maxRestSeconds = 600;

  /// Pauza se podařila naplánovat jako systémová notifikace — při konci
  /// v popředí se pak už neukazuje druhá.
  bool _restScheduled = false;

  void _startRestTimer() {
    if (state == null) return;
    final settings = _ref.read(settingsProvider).value ?? const AppSettings();
    final duration = settings.defaultRestSeconds;
    _runRest(
      DateTime.now().add(Duration(seconds: duration)),
      defaultDuration: duration,
    );
  }

  /// Spustí odpočet do [endsAt] a naplánuje notifikaci o jeho konci.
  void _runRest(DateTime endsAt, {required int defaultDuration}) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(
      restTimer: RestTimerState(
        secondsLeft: restSecondsLeft(endsAt, DateTime.now()),
        isRunning: true,
        defaultDuration: defaultDuration,
        endsAt: endsAt,
      ),
    );
    _scheduleRestNotification(endsAt);

    _restTimer?.cancel();
    _restTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      final current = state;
      final end = current?.restTimer.endsAt;
      if (current == null || end == null || !current.restTimer.isRunning) {
        timer.cancel();
        return;
      }
      final left = restSecondsLeft(end, DateTime.now());
      if (left == 0) {
        timer.cancel();
        state = current.copyWith(
          restTimer: current.restTimer.copyWith(
            secondsLeft: 0,
            isRunning: false,
          ),
        );
        unawaited(_onRestComplete());
      } else if (left != current.restTimer.secondsLeft) {
        state = current.copyWith(
          restTimer: current.restTimer.copyWith(secondsLeft: left),
        );
      }
    });
  }

  void _scheduleRestNotification(DateTime endsAt) {
    _restScheduled = false;
    final notification = _ref.read(notificationServiceProvider);
    unawaited(
      notification.scheduleRestEnd(endsAt).then((ok) {
        // Mezitím mohla pauza skončit nebo se změnit.
        if (state?.restTimer.endsAt == endsAt) _restScheduled = ok;
      }),
    );
  }

  void _cancelRestNotification() {
    _restScheduled = false;
    unawaited(_ref.read(notificationServiceProvider).cancelRestEnd());
  }

  Future<void> _onRestComplete() async {
    if (!_restScheduled) {
      // Plánování platforma neumí — notifikaci ukáže aplikace sama.
      unawaited(
        _ref.read(notificationServiceProvider).showRestTimerComplete(),
      );
    }
    _restScheduled = false;
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.heavyImpact();
  }

  /// Prodlouží nebo zkrátí běžící pauzu o [delta] sekund.
  void adjustRest(int delta) {
    final current = state;
    if (current == null) return;
    final rest = current.restTimer;
    final endsAt = rest.endsAt;
    final now = DateTime.now();
    final currentLeft =
        endsAt == null ? rest.secondsLeft : restSecondsLeft(endsAt, now);
    // Strop nesmí pauzu zkrátit: delší výchozí pauza (nastavení až 60 min)
    // nebo už prodloužená pauza zůstává, jen se dál neprodlužuje.
    final upper = [maxRestSeconds, rest.defaultDuration, currentLeft]
        .reduce((a, b) => a > b ? a : b);
    if (!rest.isRunning || endsAt == null) {
      state = current.copyWith(
        restTimer: rest.copyWith(
          secondsLeft: (rest.secondsLeft + delta).clamp(0, upper),
        ),
      );
      return;
    }
    final left = (currentLeft + delta).clamp(0, upper);
    if (left == 0) {
      skipRest();
      return;
    }
    _runRest(
      now.add(Duration(seconds: left)),
      defaultDuration: rest.defaultDuration,
    );
  }

  /// Spustí pauzu znovu od začátku.
  ///
  /// Dřív pauzu jen zrušila — odpočet zmizel a nešel znovu spustit.
  void resetRest() {
    if (state == null) return;
    _startRestTimer();
  }

  /// Uloží rozpracovaný trénink hned, ne až při dalším autosave.
  Future<void> saveDraftNow() => _saveDraft();

  void skipRest() {
    _restTimer?.cancel();
    _cancelRestNotification();
    if (state == null) return;
    state = state!.copyWith(
      restTimer: state!.restTimer.copyWith(secondsLeft: 0, isRunning: false),
    );
  }

  void startRestManually() => _startRestTimer();

  /// Ukončí trénink a zastaví všechny časovače.
  ///
  /// Provider žije po celou dobu běhu aplikace, takže bez tohoto úklidu
  /// by časovač uplynulého času i autosave tikaly dál i po dokončení.
  void clear() {
    // Neuložené poznámky se odešlou ještě před vymazáním stavu
    // (flushNotes si je přečte synchronně, než poprvé čeká na síť).
    unawaited(flushNotes());
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _autosaveTimer?.cancel();
    // Naplánovaná notifikace pauzy by jinak přišla po skončení tréninku.
    // Ruší se vždy: mohla zůstat i z konceptu, který se neobnovil.
    _cancelRestNotification();
    state = null;
  }

  /// Zahodí běžící trénink: neuloží se do historie a smaže se i koncept,
  /// takže ho aplikace při příštím spuštění nenabídne k obnovení.
  ///
  /// Poznámky ke cvikům se uloží — nepatří k tréninku, ale ke cviku.
  Future<void> discard() async {
    clear();
    try {
      await _pendingDraftSave;
    } catch (_) {
      // Nepovedené uložení konceptu nevadí, stejně se maže.
    }
    final repo = await _ref.read(workoutRepositoryProvider.future);
    await repo.clearDraft();
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _autosaveTimer?.cancel();
    for (final timer in [
      ..._noteSaveTimers.values,
      ..._recordRecheckTimers.values,
    ]) {
      timer.cancel();
    }
    super.dispose();
  }
}

final activeWorkoutProvider =
    StateNotifierProvider<ActiveWorkoutNotifier, ActiveWorkoutState?>((ref) {
  return ActiveWorkoutNotifier(ref);
});
