-- ===========================================================================
-- Bezpečnostní zpevnění podle auditu (2026-12-29)
--
-- 1. Kvóty na počet záznamů: jeden účet nesmí skriptem zaplnit databázi.
--    Kontrolují je triggery, takže platí pro RPC i pro přímé REST dotazy.
-- 2. Dočasné uživatelské jméno nové registrace bez rizika kolize.
-- 3. SECURITY DEFINER funkce ve schématu private mají pg_temp na konci
--    search_path (PostgreSQL ho jinak prohledává jako první).
--
-- Migrace je idempotentní — lze ji bezpečně spustit opakovaně.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Kvóty
-- ---------------------------------------------------------------------------
-- Limity jsou řádově nad běžným používáním (trénink má typicky 5–10 cviků
-- a 20–40 sérií). Kontrola běží jednou za příkaz nad vloženými řádky.

CREATE OR REPLACE FUNCTION private.enforce_row_quotas()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF TG_TABLE_NAME = 'workout_sessions' THEN
    IF EXISTS (
      SELECT 1 FROM (SELECT DISTINCT user_id FROM new_rows) n
      WHERE (SELECT count(*) FROM workout_sessions s
             WHERE s.user_id = n.user_id) > 5000
    ) THEN
      RAISE EXCEPTION 'Too many workouts for one account'
        USING ERRCODE = '54000';
    END IF;

  ELSIF TG_TABLE_NAME = 'workout_exercises' THEN
    IF EXISTS (
      SELECT 1 FROM (SELECT DISTINCT session_id FROM new_rows) n
      WHERE (SELECT count(*) FROM workout_exercises we
             WHERE we.session_id = n.session_id) > 50
    ) THEN
      RAISE EXCEPTION 'Too many exercises in one workout'
        USING ERRCODE = '54000';
    END IF;

  ELSIF TG_TABLE_NAME = 'logged_sets' THEN
    IF EXISTS (
      SELECT 1
      FROM (SELECT DISTINCT we.session_id
            FROM new_rows n
            JOIN workout_exercises we ON we.id = n.workout_exercise_id) s
      WHERE (SELECT count(*)
             FROM logged_sets ls
             JOIN workout_exercises we ON we.id = ls.workout_exercise_id
             WHERE we.session_id = s.session_id) > 500
    ) THEN
      RAISE EXCEPTION 'Too many sets in one workout'
        USING ERRCODE = '54000';
    END IF;

  ELSIF TG_TABLE_NAME = 'routines' THEN
    IF EXISTS (
      SELECT 1 FROM (SELECT DISTINCT user_id FROM new_rows) n
      WHERE (SELECT count(*) FROM routines r
             WHERE r.user_id = n.user_id) > 200
    ) THEN
      RAISE EXCEPTION 'Too many routines for one account'
        USING ERRCODE = '54000';
    END IF;

  ELSIF TG_TABLE_NAME = 'routine_exercises' THEN
    IF EXISTS (
      SELECT 1 FROM (SELECT DISTINCT routine_id FROM new_rows) n
      WHERE (SELECT count(*) FROM routine_exercises re
             WHERE re.routine_id = n.routine_id) > 50
    ) THEN
      RAISE EXCEPTION 'Too many exercises in one routine'
        USING ERRCODE = '54000';
    END IF;

  ELSIF TG_TABLE_NAME = 'exercise_notes' THEN
    IF EXISTS (
      SELECT 1 FROM (SELECT DISTINCT user_id FROM new_rows) n
      WHERE (SELECT count(*) FROM exercise_notes en
             WHERE en.user_id = n.user_id) > 2000
    ) THEN
      RAISE EXCEPTION 'Too many exercise notes for one account'
        USING ERRCODE = '54000';
    END IF;
  END IF;

  RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION private.enforce_row_quotas()
  FROM public, anon, authenticated;

COMMENT ON FUNCTION private.enforce_row_quotas() IS
  'Trigger: po vložení řádků zkontroluje kvóty (tréninky a rutiny na účet, cviky a série v tréninku, cviky v rutině, poznámky). Překročení = chyba 54000.';

DO $$
DECLARE
  t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'workout_sessions', 'workout_exercises', 'logged_sets',
    'routines', 'routine_exercises', 'exercise_notes'
  ]
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.%I',
                   t || '_quota', t);
    EXECUTE format(
      'CREATE TRIGGER %I AFTER INSERT ON public.%I '
      'REFERENCING NEW TABLE AS new_rows '
      'FOR EACH STATEMENT EXECUTE FUNCTION private.enforce_row_quotas()',
      t || '_quota', t);
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. Dočasné jméno nové registrace
-- ---------------------------------------------------------------------------
-- Dřív 'user_' + prvních 8 znaků ID: při desítkách tisíc účtů hrozila
-- kolize s unikátním indexem a registrace by spadla („Database error saving
-- new user“). Teď 15 hex znaků (limit jména je 20) a při kolizi náhodné.

CREATE OR REPLACE FUNCTION private.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_name text := 'user_' || substr(replace(NEW.id::text, '-', ''), 1, 15);
BEGIN
  FOR i IN 1..5 LOOP
    BEGIN
      INSERT INTO profiles (id, username) VALUES (NEW.id, v_name);
      RETURN NEW;
    EXCEPTION WHEN unique_violation THEN
      -- Profil už existuje (opakovaný trigger) — není co dělat.
      IF EXISTS (SELECT 1 FROM profiles WHERE id = NEW.id) THEN
        RETURN NEW;
      END IF;
      v_name := 'user_' || substr(md5(random()::text || clock_timestamp()::text), 1, 15);
    END;
  END LOOP;
  RAISE EXCEPTION 'Could not generate a unique username';
END;
$$;

REVOKE ALL ON FUNCTION private.handle_new_user()
  FROM public, anon, authenticated;

COMMENT ON FUNCTION private.handle_new_user() IS
  'Trigger na auth.users: založí profil s dočasným jménem user_<15 hex znaků>; při kolizi zkusí náhodné.';

-- ---------------------------------------------------------------------------
-- 3. pg_temp na konec search_path u všech SECURITY DEFINER funkcí v private
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  f regprocedure;
BEGIN
  FOR f IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'private' AND p.prosecdef
  LOOP
    EXECUTE format('ALTER FUNCTION %s SET search_path = public, private, pg_temp', f);
  END LOOP;
END;
$$;
