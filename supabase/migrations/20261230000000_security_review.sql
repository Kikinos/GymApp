-- ===========================================================================
-- Bezpečnostní zpevnění podle druhého auditu (2026-12-30)
--
-- 1. Klient nesmí přímo měnit (UPDATE) tréninky, rutiny a jejich cviky
--    a série. Aplikace je zapisuje jen přes RPC finish_workout
--    a save_routine; přímým UPDATE šlo přesouvat cviky a série mezi
--    tréninky a obejít tak kvóty na počet záznamů.
-- 2. Denní limit nově uložených tréninků — kvóty hlídaly jen celkový počet,
--    takže jeden účet mohl skriptem během chvíle zaplnit databázi.
-- 3. Trénink smí odkazovat jen na vlastní rutinu (i při přímém REST dotazu).
-- 4. Klient nepotřebuje práva TRUNCATE, TRIGGER a REFERENCES.
-- 5. Nepřihlášený uživatel (anon) nesmí volat ani pomocnou funkci
--    estimated_one_rep_max.
--
-- Migrace je idempotentní — lze ji bezpečně spustit opakovaně.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. Přímé úpravy řádků
-- ---------------------------------------------------------------------------
-- Politiky RLS pro UPDATE zůstávají (bez práva se neuplatní); kdyby se právo
-- v budoucnu vrátilo, pořád hlídají vlastníka.
REVOKE UPDATE ON public.workout_sessions, public.workout_exercises,
  public.logged_sets, public.routine_exercises, public.routine_exercise_sets
  FROM authenticated;

-- save_routine při úpravě existující rutiny mění jen název
-- (INSERT … ON CONFLICT DO UPDATE SET name); updated_at nastaví trigger.
REVOKE UPDATE ON public.routines FROM authenticated;
GRANT UPDATE (name) ON public.routines TO authenticated;

-- Aplikace u profilu mění jen uživatelské jméno; id a datum založení ne.
REVOKE UPDATE ON public.profiles FROM authenticated;
GRANT UPDATE (username) ON public.profiles TO authenticated;

-- ---------------------------------------------------------------------------
-- 2. Denní limit tréninků
-- ---------------------------------------------------------------------------
-- Začátek a konec tréninku posílá klient, pro limit proto slouží vlastní
-- sloupec s časem vložení, který nastaví vždy databáze. Starší tréninky
-- dostanou čas svého konce, aby je limit nezapočítal do dnešního dne.
ALTER TABLE public.workout_sessions
  ADD COLUMN IF NOT EXISTS inserted_at timestamptz;

UPDATE public.workout_sessions
SET inserted_at = COALESCE(finished_at, started_at)
WHERE inserted_at IS NULL;

ALTER TABLE public.workout_sessions
  ALTER COLUMN inserted_at SET DEFAULT now(),
  ALTER COLUMN inserted_at SET NOT NULL;

COMMENT ON COLUMN public.workout_sessions.inserted_at IS
  'Čas uložení tréninku do databáze (nastavuje trigger, ne klient); slouží pro denní limit.';

CREATE OR REPLACE FUNCTION private.set_inserted_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  NEW.inserted_at := now();
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.set_inserted_at()
  FROM public, anon, authenticated;

DROP TRIGGER IF EXISTS workout_sessions_inserted_at ON public.workout_sessions;
CREATE TRIGGER workout_sessions_inserted_at
  BEFORE INSERT ON public.workout_sessions
  FOR EACH ROW EXECUTE FUNCTION private.set_inserted_at();

-- Kvóty z migrace 20261229000000 doplněné o denní limit 20 tréninků.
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
    IF EXISTS (
      SELECT 1 FROM (SELECT DISTINCT user_id FROM new_rows) n
      WHERE (SELECT count(*) FROM workout_sessions s
             WHERE s.user_id = n.user_id
               AND s.inserted_at > now() - interval '1 day') > 20
    ) THEN
      RAISE EXCEPTION 'Too many workouts saved today'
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
  'Trigger: po vložení řádků zkontroluje kvóty (tréninky a rutiny na účet, nejvýše 20 nových tréninků za den, cviky a série v tréninku, cviky v rutině, poznámky). Překročení = chyba 54000.';

-- ---------------------------------------------------------------------------
-- 3. Trénink jen s vlastní rutinou
-- ---------------------------------------------------------------------------
-- Kontrola cizího klíče RLS nerespektuje, takže přímým INSERT šlo uložit
-- odkaz na rutinu jiného uživatele. finish_workout rutinu hledá pod RLS
-- a cizí odkaz nahradí NULL; politika teď totéž vynutí i mimo RPC.
DROP POLICY IF EXISTS "Users insert own sessions" ON public.workout_sessions;
CREATE POLICY "Users insert own sessions" ON public.workout_sessions
  FOR INSERT TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = user_id
    AND (routine_id IS NULL OR EXISTS (
      SELECT 1 FROM public.routines r
      WHERE r.id = routine_id AND r.user_id = (SELECT auth.uid())))
  );

-- ---------------------------------------------------------------------------
-- 4. Nepotřebná práva tabulek
-- ---------------------------------------------------------------------------
-- TRUNCATE nepodléhá RLS; přes PostgREST dosažitelný není, ale klient ho
-- nepotřebuje (obrana do hloubky).
REVOKE TRUNCATE, TRIGGER, REFERENCES ON ALL TABLES IN SCHEMA public
  FROM anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. Pomocná funkce jen pro přihlášené
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.estimated_one_rep_max(numeric, integer)
  FROM public, anon;
GRANT EXECUTE ON FUNCTION public.estimated_one_rep_max(numeric, integer)
  TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. Smazání účtu (právo na výmaz)
-- ---------------------------------------------------------------------------
-- Uživatel smí smazat jen svůj účet. Smazání řádku v auth.users odstraní
-- kaskádou profil, rutiny, tréninky, rekordy i poznámky. Funkce potřebuje
-- práva vlastníka (SECURITY DEFINER), protože klient do schématu auth nesmí;
-- je to jediná taková funkce v API a pracuje výhradně s auth.uid().
CREATE OR REPLACE FUNCTION public.delete_account()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;
  -- Nejdřív tréninky a rekordy: triggery rekordů pak při kaskádě nemají
  -- co přepočítávat a nezkoušejí zapisovat k mazanému profilu.
  DELETE FROM public.workout_sessions WHERE user_id = v_uid;
  DELETE FROM public.personal_records WHERE user_id = v_uid;
  DELETE FROM auth.users WHERE id = v_uid;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_account() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.delete_account() TO authenticated;

COMMENT ON FUNCTION public.delete_account() IS
  'Smaže účet přihlášeného uživatele i všechna jeho data (kaskádou z auth.users).';
