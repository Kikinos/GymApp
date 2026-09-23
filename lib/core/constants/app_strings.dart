/// Czech UI strings for GymLog.
abstract final class AppStrings {
  static const appName = 'GymLog';

  // Auth
  static const login = 'Přihlásit se';
  static const register = 'Registrovat se';
  static const email = 'E-mail';
  static const password = 'Heslo';
  static const magicLink = 'Přihlásit přes magic link';
  static const magicLinkSent = 'Odkaz byl odeslán na váš e-mail.';
  static const noAccount = 'Nemáte účet?';
  static const hasAccount = 'Již máte účet?';
  static const signOut = 'Odhlásit se';
  static const staySignedIn = 'Zůstat přihlášen';

  // Onboarding
  static const onboardingTitle = 'Vítejte v GymLog';
  static const username = 'Uživatelské jméno';
  static const continueBtn = 'Pokračovat';

  // Navigation
  static const home = 'Domů';
  static const routines = 'Rutiny';
  static const history = 'Historie';
  static const exercises = 'Cviky';
  static const profile = 'Profil';
  static const startWorkout = 'Spustit trénink';

  // Home
  static const greeting = 'Dobré ráno';
  static const lastWorkout = 'Poslední trénink';
  static const weeklySummary = 'Tento týden';
  static const personalRecords = 'Osobní rekordy';
  static const noWorkoutsYet = 'Zatím žádné tréninky';
  static const quickStart = 'Rychlý start';

  // Routines
  static const newRoutine = 'Nová rutina';
  static const editRoutine = 'Upravit rutinu';
  static const routineName = 'Název rutiny';
  static const addExercise = 'Přidat cvik';
  static const deleteRoutine = 'Smazat rutinu';
  static const deleteRoutineConfirm = 'Opravdu chcete smazat tuto rutinu?';
  static const save = 'Uložit';
  static const cancel = 'Zrušit';
  static const delete = 'Smazat';

  // Workout
  static const finishWorkout = 'Dokončit trénink';
  static const restTimer = 'Odpočinek';
  static const addSet = 'Přidat sérii';
  static const set = 'Série';
  static const previous = 'Předchozí';
  static const reps = 'Opak.';
  static const weight = 'kg';
  static const newPr = 'Nové PR';
  static const workoutSummary = 'Shrnutí tréninku';
  static const totalTime = 'Celkový čas';
  static const totalSets = 'Počet sérií';
  static const restoreDraft = 'Obnovit nedokončený trénink?';
  static const restoreDraftMessage =
      'Máte nedokončený trénink. Chcete ho obnovit?';

  // History
  static const workoutHistory = 'Historie tréninků';
  static const noHistory = 'Zatím žádná historie';

  // Exercises
  static const searchExercises = 'Hledat cviky...';
  static const exerciseDetail = 'Detail cviku';
  static const addToRoutine = 'Přidat do rutiny';
  static const instructions = 'Instrukce';
  static const targetMuscles = 'Cílové svaly';
  static const equipment = 'Vybavení';
  static const exerciseAttribution =
      'Cviky: ExerciseDB (AscendAPI) · oss.exercisedb.dev';

  // Profile
  static const settings = 'Nastavení';
  static const darkMode = 'Tmavý režim';
  static const weightUnit = 'Jednotky váhy';
  static const defaultRest = 'Výchozí pauza';
  static const reminder = 'Připomínka';
  static const reminderTime = 'Čas připomínky';
  static const totalWorkouts = 'Celkem tréninků';
  static const totalTimeTrained = 'Celkový čas';
  static const memberSince = 'Člen od';

  // Errors
  static const errorGeneric = 'Něco se pokazilo. Zkuste to znovu.';
  static const errorOffline = 'Jste offline. Zobrazuji uložená data.';
}
