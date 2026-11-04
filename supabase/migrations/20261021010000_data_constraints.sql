-- Kontroly dat v databázi a zákaz ručního zápisu osobních rekordů.
--
-- Klient hodnoty validuje, ale API Supabase je veřejné — kdokoli s anon
-- klíčem a vlastním účtem může posílat dotazy přímo, mimo aplikaci.
-- Databáze proto musí nesmyslná data odmítnout sama.
--
-- Limity odpovídají aplikaci: váha 0–1000 kg a opakování 0–999
-- (workout_set_row.dart), uživatelské jméno 3–20 znaků [a-zA-Z0-9_]
-- (onboarding_screen.dart), název rutiny max. 100 znaků (routine_editor).

-- Kontroly se přidají jako NOT VALID: platí hned pro každý nový či upravený
-- řádek, ale přidání neselže kvůli starším testovacím datům. Na konci se
-- je pokusíme ověřit i nad existujícími řádky.

-- profiles
ALTER TABLE profiles
  ADD CONSTRAINT profiles_username_format
    CHECK (username ~ '^[a-zA-Z0-9_]{3,20}$') NOT VALID;

-- routines
ALTER TABLE routines
  ADD CONSTRAINT routines_name_length
    CHECK (char_length(btrim(name)) BETWEEN 1 AND 100) NOT VALID,
  ADD CONSTRAINT routines_description_length
    CHECK (description IS NULL OR char_length(description) <= 1000) NOT VALID;

-- routine_exercises
ALTER TABLE routine_exercises
  ADD CONSTRAINT routine_exercises_exercise_id_length
    CHECK (char_length(exercise_id) BETWEEN 1 AND 100) NOT VALID,
  ADD CONSTRAINT routine_exercises_exercise_name_length
    CHECK (char_length(exercise_name) BETWEEN 1 AND 200) NOT VALID,
  ADD CONSTRAINT routine_exercises_gif_url_length
    CHECK (exercise_gif_url IS NULL OR char_length(exercise_gif_url) <= 2048) NOT VALID,
  ADD CONSTRAINT routine_exercises_order_index_range
    CHECK (order_index BETWEEN 0 AND 999) NOT VALID,
  ADD CONSTRAINT routine_exercises_default_sets_range
    CHECK (default_sets IS NULL OR default_sets BETWEEN 1 AND 100) NOT VALID,
  ADD CONSTRAINT routine_exercises_default_reps_range
    CHECK (default_reps IS NULL OR default_reps BETWEEN 0 AND 999) NOT VALID,
  ADD CONSTRAINT routine_exercises_default_weight_range
    CHECK (default_weight IS NULL OR default_weight BETWEEN 0 AND 1000) NOT VALID,
  ADD CONSTRAINT routine_exercises_sets_shape
    CHECK (jsonb_typeof(sets) = 'array' AND jsonb_array_length(sets) <= 100) NOT VALID;

-- workout_sessions
ALTER TABLE workout_sessions
  ADD CONSTRAINT workout_sessions_routine_name_length
    CHECK (char_length(routine_name) BETWEEN 1 AND 100) NOT VALID,
  ADD CONSTRAINT workout_sessions_notes_length
    CHECK (notes IS NULL OR char_length(notes) <= 2000) NOT VALID,
  -- Max. 2 dny: delší „trénink" je zapomenutý běžící trénink nebo podvrh.
  ADD CONSTRAINT workout_sessions_duration_range
    CHECK (duration_seconds IS NULL OR duration_seconds BETWEEN 0 AND 172800) NOT VALID;

-- logged_sets
ALTER TABLE logged_sets
  ADD CONSTRAINT logged_sets_exercise_id_length
    CHECK (char_length(exercise_id) BETWEEN 1 AND 100) NOT VALID,
  ADD CONSTRAINT logged_sets_exercise_name_length
    CHECK (char_length(exercise_name) BETWEEN 1 AND 200) NOT VALID,
  ADD CONSTRAINT logged_sets_set_number_range
    CHECK (set_number BETWEEN 1 AND 100) NOT VALID,
  ADD CONSTRAINT logged_sets_reps_range
    CHECK (reps BETWEEN 0 AND 999) NOT VALID,
  ADD CONSTRAINT logged_sets_weight_range
    CHECK (weight IS NULL OR weight BETWEEN 0 AND 1000) NOT VALID;

-- Ověření nad existujícími daty. Když některá kontrola neprojde (stará
-- testovací data), zůstane NOT VALID — nová data hlídá stejně — a do logu
-- migrace se vypíše, kterou je potřeba po vyčištění dat ověřit ručně:
--   ALTER TABLE <tabulka> VALIDATE CONSTRAINT <název>;
DO $$
DECLARE
  c record;
BEGIN
  FOR c IN
    SELECT conrelid::regclass AS tbl, conname
    FROM pg_constraint
    WHERE NOT convalidated
      AND contype = 'c'
      AND connamespace = 'public'::regnamespace
  LOOP
    BEGIN
      EXECUTE format('ALTER TABLE %s VALIDATE CONSTRAINT %I', c.tbl, c.conname);
    EXCEPTION WHEN check_violation THEN
      RAISE NOTICE 'Constraint %.% left NOT VALID: existing rows violate it',
        c.tbl, c.conname;
    END;
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- Osobní rekordy zapisuje jen trigger
-- ---------------------------------------------------------------------------
-- Rekordy počítá trigger update_personal_record (SECURITY DEFINER) z
-- uložených sérií. Klient je jen čte — dřív si mohl libovolný rekord
-- vložit nebo přepsat přímo.
DROP POLICY IF EXISTS "Users insert own PRs" ON personal_records;
DROP POLICY IF EXISTS "Users update own PRs" ON personal_records;
REVOKE INSERT, UPDATE, DELETE ON personal_records FROM anon, authenticated;
