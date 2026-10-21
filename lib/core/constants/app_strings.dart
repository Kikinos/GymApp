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
  static const loginHeadline = 'Každá\nsérie se\npočítá';
  static const loginSubtitle =
      'Plánuj rutiny, loguj série v reálném čase, sleduj rekordy.';
  static const magicLinkShort = 'Magic link';
  static const registerShort = 'Registrace';

  // Onboarding
  static const onboardingTitle = 'Vítejte v GymLog';
  static const onboardingHeadline = 'Jak ti\nmáme říkat';
  static const onboardingSubtitle =
      'Zvol si uživatelské jméno — 3 až 20 znaků, písmena, čísla a podtržítko.';
  static const registerHeadline = 'Založ si\núčet';
  static const registerSubtitle =
      'Pár vteřin a můžeš začít logovat první trénink.';
  static const goToLogin = 'Přejít na přihlášení';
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
  static const hello = 'Čau';
  static const weeklyGoal = 'Týdenní cíl';
  static const weeklyGoalDone = 'Cíl splněn. Skvělá práce!';
  static const statSets = 'SÉRIE';
  static const statTime = 'ČAS';
  static const statPr = 'PR';
  static const records = 'Rekordy';
  static const noRecordsYet = 'Zatím žádné osobní rekordy.';
  static const noWorkoutsHint =
      'Vyber rutinu a odcvič první trénink — tady pak uvidíš přehled.';
  static const detail = 'Detail';
  static const repeat = 'Opakovat';
  static const routineNotFound = 'Rutina už neexistuje.';
  static const greeting = 'Dobré ráno';
  static const lastWorkout = 'Poslední trénink';
  static const weeklySummary = 'Tento týden';
  static const personalRecords = 'Osobní rekordy';
  static const noWorkoutsYet = 'Zatím žádné tréninky';
  static const quickStart = 'Rychlý start';

  // Routines
  static const noRoutinesYet = 'Zatím žádné rutiny.';
  static const newRoutine = 'Nová rutina';
  static const editRoutine = 'Upravit rutinu';
  static const routineName = 'Název rutiny';
  static const addExercise = 'Přidat cvik';
  static const addExerciseCaps = '+ PŘIDAT CVIK Z KATALOGU';
  static const removeExercise = 'Odebrat cvik';
  static const routineContent = 'Obsah tréninku';
  static const addExercisesHint = 'Přidejte do rutiny první cvik.';
  static const errorRoutineNameRequired = 'Zadejte název rutiny.';
  static const unsavedTitle = 'Zahodit změny?';
  static const unsavedBody = 'Rutina má neuložené změny.';
  static const discard = 'Zahodit';
  static const keepEditing = 'Pokračovat v úpravách';
  static const deleteRoutine = 'Smazat rutinu';
  static const deleteRoutineConfirm = 'Opravdu chcete smazat tuto rutinu?';
  static const save = 'Uložit';
  static const cancel = 'Zrušit';
  static const delete = 'Smazat';

  // Workout
  static const workoutRunningTitle = 'Trénink už běží';
  static const resumeWorkout = 'Pokračovat';
  static const discardAndStart = 'Zahodit a začít nový';
  static const startWorkoutCaps = 'SPUSTIT TRÉNINK';
  static const workoutInProgress = 'Probíhá trénink';
  static const exerciseDone = 'Hotovo';
  static const openWorkout = 'Otevřít trénink';
  static const allExercises = 'Všechny cviky';
  static const endWorkout = 'Ukončit';
  static const restCaps = 'PAUZA';
  static const setsCaps = 'SÉRIE';
  static const repsCaps = 'OPAKOVÁNÍ';
  static const repsTitle = 'Počet opakování';
  static const skip = 'Přeskočit';
  static const startRest = 'Spustit pauzu';
  static const swipeToLog = 'Přejetím zaloguj sérii';
  static const newRecord = 'Nový rekord';
  static const completeSet = 'Označit sérii jako hotovou';
  static const uncompleteSet = 'Zrušit odškrtnutí série';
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
  static const back = 'Zpět';
  static const backHome = 'Zpět na úvod';
  static const noActiveWorkout = 'Žádný trénink teď neběží.';
  static const restore = 'Obnovit';
  static const restoreDraft = 'Obnovit nedokončený trénink?';
  static const restoreDraftMessage =
      'Máte nedokončený trénink. Chcete ho obnovit?';

  // History
  static const workoutHistory = 'Historie tréninků';
  static const noHistory = 'Zatím žádná historie';

  // Exercises
  static const searchExercises = 'Hledat cviky...';
  static const noExercisesFound = 'Žádné cviky nenalezeny.';
  static const exerciseDetail = 'Detail cviku';
  static const addToRoutine = 'Přidat do rutiny';
  static const instructions = 'Instrukce';
  static const targetMuscles = 'Cílové svaly';
  static const equipment = 'Vybavení';
  static const exerciseAttribution =
      'Cviky: ExerciseDB (AscendAPI) · oss.exercisedb.dev';

  // Profile
  static const statWorkouts = 'TRÉNINKŮ';
  static const statRecords = 'REKORDŮ';
  static const units = 'Jednotky';
  static const signOutConfirmTitle = 'Odhlásit se?';
  static const signOutConfirmBody =
      'Rozpracovaný trénink na tomto zařízení se zahodí.';
  static const dataAttribution = 'Data cviků poskytuje ExerciseDB · v1.0.0';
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
  static const retry = 'Zkusit znovu';
  static const errorGeneric = 'Něco se pokazilo. Zkuste to znovu.';
  static const errorLoadFailed = 'Data se nepodařilo načíst.';
  static const errorOffline = 'Jste offline. Zobrazuji uložená data.';

  // Auth errors — srozumitelné protějšky technických hlášek ze Supabase
  static const errorNoConnection =
      'Nepodařilo se spojit se serverem. Zkontrolujte připojení k internetu.';
  static const errorInvalidCredentials = 'Nesprávný e-mail nebo heslo.';
  static const errorEmailNotConfirmed =
      'E-mail zatím není potvrzený. Zkontrolujte schránku.';
  static const errorEmailTaken = 'Účet s tímto e-mailem už existuje.';
  static const errorInvalidEmail = 'Zadejte platný e-mail.';
  static const errorWeakPassword = 'Heslo musí mít alespoň 6 znaků.';
  static const errorTooManyRequests =
      'Příliš mnoho pokusů. Zkuste to za chvíli znovu.';
  static const errorServerUnavailable =
      'Server je dočasně nedostupný. Zkuste to za chvíli.';
  static const errorWorkoutNotSaved =
      'Trénink se nepodařilo uložit. Zůstává rozpracovaný, zkuste to znovu.';

  // Auth — validace formuláře
  static const errorEmailRequired = 'Zadejte e-mail.';
  static const errorPasswordRequired = 'Zadejte heslo.';
  static const showPassword = 'Zobrazit heslo';
  static const hidePassword = 'Skrýt heslo';
}
