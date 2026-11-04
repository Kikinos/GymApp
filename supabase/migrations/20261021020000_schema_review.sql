-- Opravy z kontroly schématu (2026-10-21).
--
--  1. Osobní rekordy podle odhadu 1RM místo nezávislých maxim.
--  2. Pořadí cviků v uloženém tréninku (logged_sets.exercise_order).
--  3. Unikátnost uživatelského jména bez ohledu na velikost písmen.
--  4. NOT NULL u časových razítek.
--  5. Odstranění nepoužívaných sloupců a indexů, úklid rozpracovaných tréninků.
--  6. Indexy podle skutečných dotazů aplikace, kontrola finished_at >= started_at.
--  7. Statistiky profilu počítané v databázi.
--  8. RLS politiky jen pro přihlášené, auth.uid() vyhodnocené jednou za dotaz.

-- ===========================================================================
-- 1. Osobní rekordy podle odhadu 1RM
-- ===========================================================================
-- Starý trigger držel max_weight a max_reps každé zvlášť — z 100 kg × 10
-- a pozdějších 120 kg × 3 vznikl rekord „120 kg × 10", který nikdo nezvedl.
-- achieved_at se navíc přepisoval každou sérií, takže „PR tento týden"
-- počítal skoro každý odcvičený cvik. Smazání tréninku rekord nevrátilo.
--
-- Nově je rekord jedna konkrétní série s nejvyšším odhadem 1RM (Epley).
-- Rekord se vždy přepočítá z uložených sérií, takže sedí i po smazání
-- nebo úpravě tréninku. achieved_at je čas té série — mění se jen
-- při skutečném zlepšení.

-- Epleyho vzorec: 1RM ≈ váha × (1 + opakování / 30); u jednoho opakování
-- je to přímo váha. Bez váhy (cviky s vlastní vahou) se 1RM neodhaduje.
-- Stejný výpočet má klient v lib/core/utils/one_rep_max.dart.
CREATE OR REPLACE FUNCTION public.estimated_one_rep_max(
  p_weight numeric,
  p_reps   int
)
RETURNS numeric
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT CASE
    WHEN p_weight IS NULL OR p_weight <= 0 OR p_reps IS NULL OR p_reps <= 0
      THEN NULL
    WHEN p_reps = 1 THEN p_weight
    ELSE round(p_weight * (1 + p_reps / 30.0), 2)
  END;
$$;

ALTER TABLE personal_records
  ADD COLUMN IF NOT EXISTS estimated_1rm numeric(7,2),
  -- Trénink, ve kterém rekord padl — pro odznak „2× PR" u tréninku.
  ADD COLUMN IF NOT EXISTS session_id uuid
    REFERENCES workout_sessions(id) ON DELETE SET NULL;

-- Přepočítá rekordy uživatele z jeho uložených sérií.
-- p_exercises = NULL znamená všechny cviky.
--
-- SECURITY DEFINER: klient do personal_records zapisovat nesmí
-- (20261021010000_data_constraints), přepočet volají jen triggery.
CREATE OR REPLACE FUNCTION public.refresh_personal_records(
  p_user      uuid,
  p_exercises text[] DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  WITH best AS (
    SELECT DISTINCT ON (ls.exercise_id)
      ls.exercise_id,
      ls.exercise_name,
      ls.weight,
      ls.reps,
      estimated_one_rep_max(ls.weight, ls.reps) AS e1rm,
      ls.session_id,
      COALESCE(ls.logged_at, ws.finished_at, ws.started_at) AS achieved_at
    FROM logged_sets ls
    JOIN workout_sessions ws ON ws.id = ls.session_id
    WHERE ws.user_id = p_user
      AND ls.reps > 0
      AND (p_exercises IS NULL OR ls.exercise_id = ANY (p_exercises))
    -- Nejvyšší 1RM; u cviků bez váhy nejvíc opakování; při shodě
    -- nejstarší série — rekord padl tehdy, ne při pozdějším vyrovnání.
    ORDER BY ls.exercise_id,
             e1rm DESC NULLS LAST,
             ls.reps DESC,
             achieved_at ASC
  ),
  removed AS (
    DELETE FROM personal_records pr
    WHERE pr.user_id = p_user
      AND (p_exercises IS NULL OR pr.exercise_id = ANY (p_exercises))
      AND NOT EXISTS (SELECT 1 FROM best b WHERE b.exercise_id = pr.exercise_id)
  )
  INSERT INTO personal_records (
    user_id, exercise_id, exercise_name,
    max_weight, max_reps, estimated_1rm, session_id, achieved_at
  )
  SELECT p_user, b.exercise_id, b.exercise_name,
         b.weight, b.reps, b.e1rm, b.session_id, b.achieved_at
  FROM best b
  ON CONFLICT (user_id, exercise_id) DO UPDATE
    SET exercise_name = EXCLUDED.exercise_name,
        max_weight    = EXCLUDED.max_weight,
        max_reps      = EXCLUDED.max_reps,
        estimated_1rm = EXCLUDED.estimated_1rm,
        session_id    = EXCLUDED.session_id,
        achieved_at   = EXCLUDED.achieved_at;
END;
$$;

REVOKE ALL ON FUNCTION public.refresh_personal_records(uuid, text[])
  FROM public, anon, authenticated;

-- Triggery jsou na úrovni příkazu: uložení tréninku s 20 sériemi
-- přepočítá rekordy jednou, ne dvacetkrát.
CREATE OR REPLACE FUNCTION public.logged_sets_refresh_prs_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT n.exercise_id))
  FROM new_rows n
  JOIN workout_sessions ws ON ws.id = n.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.logged_sets_refresh_prs_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Při mazání celého tréninku už session neexistuje a join nic nenajde;
  -- ten případ řeší trigger na workout_sessions.
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT o.exercise_id))
  FROM old_rows o
  JOIN workout_sessions ws ON ws.id = o.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.logged_sets_refresh_prs_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT c.exercise_id))
  FROM (
    SELECT session_id, exercise_id FROM old_rows
    UNION
    SELECT session_id, exercise_id FROM new_rows
  ) c
  JOIN workout_sessions ws ON ws.id = c.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION public.workout_sessions_refresh_prs_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  PERFORM refresh_personal_records(o.user_id)
  FROM (SELECT DISTINCT user_id FROM old_rows) o
  -- Při smazání účtu se rekordy smažou kaskádou, přepočet není potřeba.
  WHERE EXISTS (SELECT 1 FROM profiles p WHERE p.id = o.user_id);
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS after_set_logged ON logged_sets;
DROP FUNCTION IF EXISTS public.update_personal_record();

-- Migrace musí jít spustit znovu (SQL editor Supabase), proto nejdřív DROP.
DROP TRIGGER IF EXISTS logged_sets_prs_insert ON logged_sets;
DROP TRIGGER IF EXISTS logged_sets_prs_delete ON logged_sets;
DROP TRIGGER IF EXISTS logged_sets_prs_update ON logged_sets;
DROP TRIGGER IF EXISTS workout_sessions_prs_delete ON workout_sessions;

CREATE TRIGGER logged_sets_prs_insert
  AFTER INSERT ON logged_sets
  REFERENCING NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION logged_sets_refresh_prs_insert();

CREATE TRIGGER logged_sets_prs_delete
  AFTER DELETE ON logged_sets
  REFERENCING OLD TABLE AS old_rows
  FOR EACH STATEMENT EXECUTE FUNCTION logged_sets_refresh_prs_delete();

CREATE TRIGGER logged_sets_prs_update
  AFTER UPDATE ON logged_sets
  REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION logged_sets_refresh_prs_update();

CREATE TRIGGER workout_sessions_prs_delete
  AFTER DELETE ON workout_sessions
  REFERENCING OLD TABLE AS old_rows
  FOR EACH STATEMENT EXECUTE FUNCTION workout_sessions_refresh_prs_delete();

-- ===========================================================================
-- 2. Pořadí cviků v uloženém tréninku
-- ===========================================================================
-- Série se dřív řadily jen podle set_number, takže detail tréninku
-- střídal cviky: Bench 1, Dřep 1, Bench 2, Dřep 2…
ALTER TABLE logged_sets
  ADD COLUMN IF NOT EXISTS exercise_order int NOT NULL DEFAULT 0;

ALTER TABLE logged_sets
  DROP CONSTRAINT IF EXISTS logged_sets_exercise_order_range,
  ADD CONSTRAINT logged_sets_exercise_order_range
    CHECK (exercise_order BETWEEN 0 AND 999);

-- ===========================================================================
-- 3. Uživatelské jméno unikátní bez ohledu na velikost písmen
-- ===========================================================================
-- is_username_available porovnává přes lower(), ale UNIQUE na sloupci
-- rozlišuje velikost — dvě souběžné registrace „Kiki" a „kiki" by prošly.
-- Pokud v databázi už takové dvojice jsou, index se nevytvoří a migrace
-- to jen ohlásí; po přejmenování stačí blok spustit znovu.
DO $$
BEGIN
  CREATE UNIQUE INDEX IF NOT EXISTS profiles_username_lower_key
    ON profiles (lower(username));
  -- Původní omezení je teď nadbytečné.
  ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_username_key;
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'profiles_username_lower_key not created: usernames differing only in case exist';
END;
$$;

-- ===========================================================================
-- 4. Časová razítka NOT NULL
-- ===========================================================================
-- Aplikace je čte bez kontroly na NULL (DateTime.parse).
UPDATE profiles SET created_at = now() WHERE created_at IS NULL;
UPDATE routines SET created_at = now() WHERE created_at IS NULL;
UPDATE routines SET updated_at = created_at WHERE updated_at IS NULL;
UPDATE logged_sets SET logged_at = now() WHERE logged_at IS NULL;

ALTER TABLE profiles    ALTER COLUMN created_at SET NOT NULL;
ALTER TABLE routines    ALTER COLUMN created_at SET NOT NULL,
                        ALTER COLUMN updated_at SET NOT NULL;
ALTER TABLE logged_sets ALTER COLUMN logged_at  SET NOT NULL;

-- ===========================================================================
-- 5. Úklid
-- ===========================================================================
-- default_* jsou pozůstatek formátu před sloupcem sets (JSONB). Ten je
-- NOT NULL, takže je aplikace nikdy nečetla. Kontroly z předchozí
-- migrace se odstraní spolu se sloupci.
ALTER TABLE routine_exercises
  DROP COLUMN IF EXISTS default_sets,
  DROP COLUMN IF EXISTS default_reps,
  DROP COLUMN IF EXISTS default_weight;

-- RPE aplikace nikdy nezadávala.
ALTER TABLE logged_sets DROP COLUMN IF EXISTS rpe;

-- Nahrazeny indexy níže, resp. pokryty UNIQUE(user_id, exercise_id).
DROP INDEX IF EXISTS idx_personal_records_user_id;
DROP INDEX IF EXISTS idx_workout_sessions_user_id;

-- Nedokončené tréninky ze staršího postupu, kdy se session zakládala
-- už při startu. Nová verze je nevytváří, v historii se nezobrazovaly.
DELETE FROM workout_sessions
WHERE finished_at IS NULL
  AND started_at < now() - interval '2 days';

-- ===========================================================================
-- 6. Indexy a kontrola časů
-- ===========================================================================
-- Historie, poslední trénink a tento týden: user_id + řazení podle začátku.
CREATE INDEX IF NOT EXISTS idx_workout_sessions_user_started
  ON workout_sessions (user_id, started_at DESC);
-- Poslední rekordy na domovské obrazovce.
CREATE INDEX IF NOT EXISTS idx_personal_records_user_achieved
  ON personal_records (user_id, achieved_at DESC);
-- Přepočet rekordů, „minulý výkon" a graf progrese cviku.
CREATE INDEX IF NOT EXISTS idx_logged_sets_exercise
  ON logged_sets (exercise_id, session_id);
-- Cizí klíč session_id (ON DELETE SET NULL) bez indexu prochází celou tabulku.
CREATE INDEX IF NOT EXISTS idx_personal_records_session
  ON personal_records (session_id);

ALTER TABLE workout_sessions
  DROP CONSTRAINT IF EXISTS workout_sessions_finished_after_start,
  ADD CONSTRAINT workout_sessions_finished_after_start
    CHECK (finished_at IS NULL OR finished_at >= started_at) NOT VALID;

DO $$
BEGIN
  ALTER TABLE workout_sessions
    VALIDATE CONSTRAINT workout_sessions_finished_after_start;
EXCEPTION WHEN check_violation THEN
  RAISE NOTICE 'workout_sessions_finished_after_start left NOT VALID: existing rows violate it';
END;
$$;

-- ===========================================================================
-- Funkce ukládání bez odstraněných sloupců, s pořadím cviků
-- ===========================================================================
CREATE OR REPLACE FUNCTION public.finish_workout(
  p_session jsonb,
  p_sets    jsonb
)
RETURNS workout_sessions
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_id  uuid := (p_session->>'id')::uuid;
  v_row workout_sessions;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_row FROM workout_sessions WHERE id = v_id FOR UPDATE;
  IF FOUND AND v_row.finished_at IS NOT NULL THEN
    RETURN v_row;
  END IF;

  INSERT INTO workout_sessions (
    id, user_id, routine_id, routine_name,
    started_at, finished_at, duration_seconds, notes
  )
  VALUES (
    v_id,
    auth.uid(),
    (SELECT r.id FROM routines r
      WHERE r.id = (p_session->>'routine_id')::uuid),
    p_session->>'routine_name',
    (p_session->>'started_at')::timestamptz,
    -- Konec nesmí být před začátkem (workout_sessions_finished_after_start).
    -- Rozjeté hodiny zařízení ale nesmí uložení tréninku shodit.
    GREATEST(
      COALESCE((p_session->>'finished_at')::timestamptz, now()),
      (p_session->>'started_at')::timestamptz
    ),
    (p_session->>'duration_seconds')::int,
    NULLIF(btrim(p_session->>'notes'), '')
  )
  ON CONFLICT (id) DO UPDATE
    SET finished_at      = GREATEST(EXCLUDED.finished_at,
                                    workout_sessions.started_at),
        duration_seconds = EXCLUDED.duration_seconds,
        notes            = EXCLUDED.notes
    WHERE workout_sessions.user_id = auth.uid()
  RETURNING * INTO v_row;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Workout session not found' USING ERRCODE = '42501';
  END IF;

  INSERT INTO logged_sets (
    id, session_id, exercise_id, exercise_name, exercise_order,
    set_number, reps, weight, logged_at
  )
  SELECT
    gen_random_uuid(), v_id, s.exercise_id, s.exercise_name,
    COALESCE(s.exercise_order, 0),
    s.set_number, s.reps, s.weight, COALESCE(s.logged_at, now())
  FROM jsonb_to_recordset(COALESCE(p_sets, '[]'::jsonb)) AS s(
    exercise_id    text,
    exercise_name  text,
    exercise_order int,
    set_number     int,
    reps           int,
    weight         numeric,
    logged_at      timestamptz
  );

  RETURN v_row;
END;
$$;

CREATE OR REPLACE FUNCTION public.save_routine(
  p_routine   jsonb,
  p_exercises jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_id uuid := (p_routine->>'id')::uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;

  INSERT INTO routines (id, user_id, name, description, created_at)
  VALUES (
    v_id,
    auth.uid(),
    p_routine->>'name',
    p_routine->>'description',
    COALESCE((p_routine->>'created_at')::timestamptz, now())
  )
  ON CONFLICT (id) DO UPDATE
    SET name        = EXCLUDED.name,
        description = EXCLUDED.description
    WHERE routines.user_id = auth.uid();

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Routine not found' USING ERRCODE = '42501';
  END IF;

  DELETE FROM routine_exercises WHERE routine_id = v_id;

  INSERT INTO routine_exercises (
    id, routine_id, exercise_id, exercise_name, exercise_gif_url,
    order_index, sets
  )
  SELECT
    CASE
      WHEN e.id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      THEN e.id::uuid
      ELSE gen_random_uuid()
    END,
    v_id,
    e.exercise_id,
    e.exercise_name,
    e.exercise_gif_url,
    COALESCE(e.order_index, 0),
    COALESCE(e.sets, '[]'::jsonb)
  FROM jsonb_to_recordset(COALESCE(p_exercises, '[]'::jsonb)) AS e(
    id               text,
    exercise_id      text,
    exercise_name    text,
    exercise_gif_url text,
    order_index      int,
    sets             jsonb
  );

  RETURN v_id;
END;
$$;

-- ===========================================================================
-- 7. Statistiky profilu
-- ===========================================================================
-- Dřív klient stahoval všechny tréninky kvůli součtu délky a všechny
-- rekordy kvůli jejich počtu.
CREATE OR REPLACE FUNCTION public.get_profile_stats()
RETURNS TABLE (
  total_workouts         bigint,
  total_duration_seconds bigint,
  total_volume_kg        numeric,
  personal_record_count  bigint
)
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT
    (SELECT count(*) FROM workout_sessions
      WHERE user_id = auth.uid() AND finished_at IS NOT NULL),
    (SELECT COALESCE(sum(duration_seconds), 0) FROM workout_sessions
      WHERE user_id = auth.uid() AND finished_at IS NOT NULL),
    (SELECT COALESCE(sum(ls.weight * ls.reps), 0)
       FROM logged_sets ls
       JOIN workout_sessions ws ON ws.id = ls.session_id
      WHERE ws.user_id = auth.uid()),
    (SELECT count(*) FROM personal_records WHERE user_id = auth.uid());
$$;

REVOKE ALL ON FUNCTION public.get_profile_stats() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_stats() TO authenticated;

-- ===========================================================================
-- 8. RLS politiky
-- ===========================================================================
-- (select auth.uid()) se vyhodnotí jednou za dotaz, ne pro každý řádek
-- (doporučení linteru Supabase). TO authenticated: nepřihlášený klient
-- politiky vůbec nevyhodnocuje.
DROP POLICY IF EXISTS "Users can view own profile" ON profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON profiles;
DROP POLICY IF EXISTS "Users insert own profile" ON profiles;
CREATE POLICY "Users can view own profile" ON profiles FOR SELECT
  TO authenticated USING ((select auth.uid()) = id);
CREATE POLICY "Users can update own profile" ON profiles FOR UPDATE
  TO authenticated USING ((select auth.uid()) = id);
CREATE POLICY "Users insert own profile" ON profiles FOR INSERT
  TO authenticated WITH CHECK ((select auth.uid()) = id);

DROP POLICY IF EXISTS "Users see own routines" ON routines;
DROP POLICY IF EXISTS "Users insert own routines" ON routines;
DROP POLICY IF EXISTS "Users update own routines" ON routines;
DROP POLICY IF EXISTS "Users delete own routines" ON routines;
CREATE POLICY "Users see own routines" ON routines FOR SELECT
  TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Users insert own routines" ON routines FOR INSERT
  TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "Users update own routines" ON routines FOR UPDATE
  TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Users delete own routines" ON routines FOR DELETE
  TO authenticated USING ((select auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users see own routine exercises" ON routine_exercises;
DROP POLICY IF EXISTS "Users insert own routine exercises" ON routine_exercises;
DROP POLICY IF EXISTS "Users update own routine exercises" ON routine_exercises;
DROP POLICY IF EXISTS "Users delete own routine exercises" ON routine_exercises;
CREATE POLICY "Users see own routine exercises" ON routine_exercises FOR SELECT
  TO authenticated USING (EXISTS (
    SELECT 1 FROM routines r
    WHERE r.id = routine_id AND r.user_id = (select auth.uid())));
CREATE POLICY "Users insert own routine exercises" ON routine_exercises FOR INSERT
  TO authenticated WITH CHECK (EXISTS (
    SELECT 1 FROM routines r
    WHERE r.id = routine_id AND r.user_id = (select auth.uid())));
CREATE POLICY "Users update own routine exercises" ON routine_exercises FOR UPDATE
  TO authenticated USING (EXISTS (
    SELECT 1 FROM routines r
    WHERE r.id = routine_id AND r.user_id = (select auth.uid())));
CREATE POLICY "Users delete own routine exercises" ON routine_exercises FOR DELETE
  TO authenticated USING (EXISTS (
    SELECT 1 FROM routines r
    WHERE r.id = routine_id AND r.user_id = (select auth.uid())));

DROP POLICY IF EXISTS "Users see own sessions" ON workout_sessions;
DROP POLICY IF EXISTS "Users insert own sessions" ON workout_sessions;
DROP POLICY IF EXISTS "Users update own sessions" ON workout_sessions;
DROP POLICY IF EXISTS "Users delete own sessions" ON workout_sessions;
CREATE POLICY "Users see own sessions" ON workout_sessions FOR SELECT
  TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Users insert own sessions" ON workout_sessions FOR INSERT
  TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "Users update own sessions" ON workout_sessions FOR UPDATE
  TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Users delete own sessions" ON workout_sessions FOR DELETE
  TO authenticated USING ((select auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users see own logged sets" ON logged_sets;
DROP POLICY IF EXISTS "Users insert own logged sets" ON logged_sets;
DROP POLICY IF EXISTS "Users update own logged sets" ON logged_sets;
DROP POLICY IF EXISTS "Users delete own logged sets" ON logged_sets;
CREATE POLICY "Users see own logged sets" ON logged_sets FOR SELECT
  TO authenticated USING (EXISTS (
    SELECT 1 FROM workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users insert own logged sets" ON logged_sets FOR INSERT
  TO authenticated WITH CHECK (EXISTS (
    SELECT 1 FROM workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users update own logged sets" ON logged_sets FOR UPDATE
  TO authenticated USING (EXISTS (
    SELECT 1 FROM workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users delete own logged sets" ON logged_sets FOR DELETE
  TO authenticated USING (EXISTS (
    SELECT 1 FROM workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));

DROP POLICY IF EXISTS "Users see own PRs" ON personal_records;
CREATE POLICY "Users see own PRs" ON personal_records FOR SELECT
  TO authenticated USING ((select auth.uid()) = user_id);

-- Linter Supabase: funkce bez pevného search_path.
ALTER FUNCTION public.update_updated_at() SET search_path = public;

-- ===========================================================================
-- Přepočet existujících rekordů novým způsobem
-- ===========================================================================
SELECT refresh_personal_records(p.id) FROM profiles p;

NOTIFY pgrst, 'reload schema';
