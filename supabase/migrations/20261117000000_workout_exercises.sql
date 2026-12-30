-- Cviky v uloženém tréninku jako samostatná tabulka (2026-11-17).
--
-- Během tréninku jde cviky přeřadit, nahradit, odebrat a ke každému
-- napsat poznámku. Poznámka patří ke cviku, ne k sérii, a v logged_sets
-- se u každé série opakovalo ID, název a pořadí cviku (redundance).
--
--   workout_sessions 1─N workout_exercises 1─N logged_sets
--
-- Souměrné s rutinou (routines 1─N routine_exercises 1─N
-- routine_exercise_sets).
--
--  1. Nová tabulka workout_exercises (pořadí, cvik, poznámka).
--  2. Převod existujících sérií: každá dvojice (trénink, pořadí, cvik)
--     z logged_sets se stane jedním řádkem workout_exercises.
--  3. logged_sets: místo session_id/exercise_id/exercise_name/exercise_order
--     jen cizí klíč workout_exercise_id.
--  4. Funkce a triggery (rekordy, finish_workout, statistiky) přes nový join.
--     finish_workout bere cviky se sériemi (p_exercises) místo plochých sérií.
--
-- Spustit jde opakovaně: převod dat běží jen dokud logged_sets má sloupec
-- session_id, ostatní kroky jsou IF NOT EXISTS / DROP + CREATE.
-- POZOR: po spuštění funguje jen nová verze aplikace (jiné parametry
-- finish_workout a jiné čtení sérií).

-- ===========================================================================
-- 1. Tabulka workout_exercises
-- ===========================================================================
CREATE TABLE IF NOT EXISTS public.workout_exercises (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id    uuid NOT NULL
    REFERENCES public.workout_sessions(id) ON DELETE CASCADE,
  position      int  NOT NULL,
  exercise_id   text NOT NULL,
  exercise_name text NOT NULL,
  note          text,
  CONSTRAINT workout_exercises_position_key
    UNIQUE (session_id, position),
  CONSTRAINT workout_exercises_position_range
    CHECK (position BETWEEN 0 AND 999),
  CONSTRAINT workout_exercises_exercise_id_length
    CHECK (char_length(exercise_id) BETWEEN 1 AND 100),
  CONSTRAINT workout_exercises_exercise_name_length
    CHECK (char_length(exercise_name) BETWEEN 1 AND 200),
  CONSTRAINT workout_exercises_note_length
    CHECK (note IS NULL OR char_length(note) BETWEEN 1 AND 1000)
);
-- Index pro cizí klíč session_id tvoří UNIQUE výše (session_id je první).

-- Historie cviku (detail cviku → záložka Historie) a přepočet rekordů.
CREATE INDEX IF NOT EXISTS idx_workout_exercises_exercise
  ON public.workout_exercises (exercise_id, session_id);

ALTER TABLE public.workout_exercises ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users see own workout exercises"    ON public.workout_exercises;
DROP POLICY IF EXISTS "Users insert own workout exercises" ON public.workout_exercises;
DROP POLICY IF EXISTS "Users update own workout exercises" ON public.workout_exercises;
DROP POLICY IF EXISTS "Users delete own workout exercises" ON public.workout_exercises;
CREATE POLICY "Users see own workout exercises" ON public.workout_exercises
  FOR SELECT TO authenticated USING (EXISTS (
    SELECT 1 FROM public.workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users insert own workout exercises" ON public.workout_exercises
  FOR INSERT TO authenticated WITH CHECK (EXISTS (
    SELECT 1 FROM public.workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users update own workout exercises" ON public.workout_exercises
  FOR UPDATE TO authenticated USING (EXISTS (
    SELECT 1 FROM public.workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users delete own workout exercises" ON public.workout_exercises
  FOR DELETE TO authenticated USING (EXISTS (
    SELECT 1 FROM public.workout_sessions ws
    WHERE ws.id = session_id AND ws.user_id = (select auth.uid())));

-- Supabase novou tabulku automaticky zpřístupní i anon (viz api_hardening).
REVOKE ALL ON public.workout_exercises FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.workout_exercises TO authenticated;

-- ===========================================================================
-- 2. + 3. Převod logged_sets
-- ===========================================================================
ALTER TABLE public.logged_sets
  ADD COLUMN IF NOT EXISTS workout_exercise_id uuid
    REFERENCES public.workout_exercises(id) ON DELETE CASCADE;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name   = 'logged_sets'
      AND column_name  = 'session_id'
  ) THEN
    -- Jeden cvik tréninku = jedna trojice (trénink, pořadí, cvik). Stejný
    -- cvik dvakrát v tréninku má různé pořadí, zůstanou tedy dva řádky.
    -- Pozice se přečíslují 0, 1, 2… podle dosavadního pořadí; při shodě
    -- rozhoduje čas první série. Název je ten z poslední série.
    DROP TABLE IF EXISTS pg_temp._we_map;
    CREATE TEMP TABLE _we_map ON COMMIT DROP AS
    SELECT gen_random_uuid() AS id,
           session_id,
           exercise_order,
           exercise_id,
           (row_number() OVER (PARTITION BY session_id
                               ORDER BY exercise_order, min(logged_at), exercise_id)
            - 1)::int AS position,
           (array_agg(exercise_name ORDER BY logged_at DESC))[1] AS exercise_name
    FROM public.logged_sets
    WHERE workout_exercise_id IS NULL
    GROUP BY session_id, exercise_order, exercise_id;

    INSERT INTO public.workout_exercises
      (id, session_id, position, exercise_id, exercise_name)
    SELECT id, session_id, position, exercise_id, exercise_name
    FROM _we_map;

    UPDATE public.logged_sets ls
    SET workout_exercise_id = m.id
    FROM _we_map m
    WHERE ls.workout_exercise_id IS NULL
      AND ls.session_id     = m.session_id
      AND ls.exercise_order = m.exercise_order
      AND ls.exercise_id    = m.exercise_id;

    -- Staré omezení pořadí je nad sloupci, které zmizí. Musí pryč před
    -- přečíslováním, jinak by ho přesun 2 → 1 dočasně porušil.
    ALTER TABLE public.logged_sets
      DROP CONSTRAINT IF EXISTS logged_sets_position_key;

    -- Série cviku 1, 2, 3… bez děr a duplicit (stará data mohla mít obojí).
    UPDATE public.logged_sets ls
    SET set_number = r.rn
    FROM (
      SELECT id,
             row_number() OVER (PARTITION BY workout_exercise_id
                                ORDER BY set_number, logged_at, id)::int AS rn
      FROM public.logged_sets
    ) r
    WHERE r.id = ls.id
      AND ls.set_number <> r.rn;

    -- Politiky odkazují na session_id; nové jsou níže.
    DROP POLICY IF EXISTS "Users see own logged sets"    ON public.logged_sets;
    DROP POLICY IF EXISTS "Users insert own logged sets" ON public.logged_sets;
    DROP POLICY IF EXISTS "Users update own logged sets" ON public.logged_sets;
    DROP POLICY IF EXISTS "Users delete own logged sets" ON public.logged_sets;

    -- S nimi zmizí i jejich CHECK omezení a index idx_logged_sets_exercise.
    ALTER TABLE public.logged_sets
      DROP COLUMN session_id,
      DROP COLUMN exercise_id,
      DROP COLUMN exercise_name,
      DROP COLUMN exercise_order;
  END IF;
END;
$$;

ALTER TABLE public.logged_sets
  ALTER COLUMN workout_exercise_id SET NOT NULL;

-- Pořadí série v rámci cviku. Index pokrývá i cizí klíč workout_exercise_id.
ALTER TABLE public.logged_sets
  DROP CONSTRAINT IF EXISTS logged_sets_position_key,
  ADD CONSTRAINT logged_sets_position_key UNIQUE (workout_exercise_id, set_number);

DROP POLICY IF EXISTS "Users see own logged sets"    ON public.logged_sets;
DROP POLICY IF EXISTS "Users insert own logged sets" ON public.logged_sets;
DROP POLICY IF EXISTS "Users update own logged sets" ON public.logged_sets;
DROP POLICY IF EXISTS "Users delete own logged sets" ON public.logged_sets;
CREATE POLICY "Users see own logged sets" ON public.logged_sets
  FOR SELECT TO authenticated USING (EXISTS (
    SELECT 1 FROM public.workout_exercises we
    JOIN public.workout_sessions ws ON ws.id = we.session_id
    WHERE we.id = workout_exercise_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users insert own logged sets" ON public.logged_sets
  FOR INSERT TO authenticated WITH CHECK (EXISTS (
    SELECT 1 FROM public.workout_exercises we
    JOIN public.workout_sessions ws ON ws.id = we.session_id
    WHERE we.id = workout_exercise_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users update own logged sets" ON public.logged_sets
  FOR UPDATE TO authenticated USING (EXISTS (
    SELECT 1 FROM public.workout_exercises we
    JOIN public.workout_sessions ws ON ws.id = we.session_id
    WHERE we.id = workout_exercise_id AND ws.user_id = (select auth.uid())));
CREATE POLICY "Users delete own logged sets" ON public.logged_sets
  FOR DELETE TO authenticated USING (EXISTS (
    SELECT 1 FROM public.workout_exercises we
    JOIN public.workout_sessions ws ON ws.id = we.session_id
    WHERE we.id = workout_exercise_id AND ws.user_id = (select auth.uid())));

-- ===========================================================================
-- 4. Funkce a triggery
-- ===========================================================================

-- Přepočet osobních rekordů — stejná pravidla, cvik se bere z workout_exercises.
CREATE OR REPLACE FUNCTION private.refresh_personal_records(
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
    SELECT DISTINCT ON (we.exercise_id)
      we.exercise_id,
      we.exercise_name,
      ls.weight,
      ls.reps,
      estimated_one_rep_max(ls.weight, ls.reps) AS e1rm,
      we.session_id,
      ls.logged_at AS achieved_at
    FROM logged_sets ls
    JOIN workout_exercises we ON we.id = ls.workout_exercise_id
    JOIN workout_sessions ws ON ws.id = we.session_id
    WHERE ws.user_id = p_user
      AND ls.reps > 0
      AND (p_exercises IS NULL OR we.exercise_id = ANY (p_exercises))
    -- Nejvyšší 1RM; u cviků bez váhy nejvíc opakování; při shodě
    -- nejstarší série — rekord padl tehdy, ne při pozdějším vyrovnání.
    ORDER BY we.exercise_id,
             e1rm DESC NULLS LAST,
             ls.reps DESC,
             ls.logged_at ASC
  ),
  removed AS (
    DELETE FROM personal_records pr
    WHERE pr.user_id = p_user
      AND (p_exercises IS NULL OR pr.exercise_id = ANY (p_exercises))
      AND NOT EXISTS (SELECT 1 FROM best b WHERE b.exercise_id = pr.exercise_id)
  )
  INSERT INTO personal_records (
    user_id, exercise_id, exercise_name,
    weight, reps, estimated_1rm, session_id, achieved_at
  )
  SELECT p_user, b.exercise_id, b.exercise_name,
         b.weight, b.reps, b.e1rm, b.session_id, b.achieved_at
  FROM best b
  ON CONFLICT (user_id, exercise_id) DO UPDATE
    SET exercise_name = EXCLUDED.exercise_name,
        weight        = EXCLUDED.weight,
        reps          = EXCLUDED.reps,
        estimated_1rm = EXCLUDED.estimated_1rm,
        session_id    = EXCLUDED.session_id,
        achieved_at   = EXCLUDED.achieved_at;
END;
$$;

REVOKE ALL ON FUNCTION private.refresh_personal_records(uuid, text[])
  FROM public, anon, authenticated;

-- Triggery na logged_sets: cvik a uživatel se dohledají přes workout_exercises.
CREATE OR REPLACE FUNCTION private.logged_sets_refresh_prs_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
BEGIN
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT we.exercise_id))
  FROM new_rows n
  JOIN workout_exercises we ON we.id = n.workout_exercise_id
  JOIN workout_sessions ws ON ws.id = we.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION private.logged_sets_refresh_prs_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
BEGIN
  -- Při mazání celého cviku nebo tréninku join nic nenajde; ty případy
  -- řeší triggery na workout_exercises a workout_sessions.
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT we.exercise_id))
  FROM old_rows o
  JOIN workout_exercises we ON we.id = o.workout_exercise_id
  JOIN workout_sessions ws ON ws.id = we.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION private.logged_sets_refresh_prs_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
BEGIN
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT we.exercise_id))
  FROM (
    SELECT workout_exercise_id FROM old_rows
    UNION
    SELECT workout_exercise_id FROM new_rows
  ) c
  JOIN workout_exercises we ON we.id = c.workout_exercise_id
  JOIN workout_sessions ws ON ws.id = we.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

-- Triggery na workout_exercises: smazání cviku (série zmizí kaskádou)
-- a změna cviku přepočítají rekordy dotčených cviků.
CREATE OR REPLACE FUNCTION private.workout_exercises_refresh_prs_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
AS $$
BEGIN
  -- Při mazání celého tréninku session už neexistuje; řeší to trigger
  -- workout_sessions_prs_delete.
  PERFORM refresh_personal_records(ws.user_id, array_agg(DISTINCT o.exercise_id))
  FROM old_rows o
  JOIN workout_sessions ws ON ws.id = o.session_id
  GROUP BY ws.user_id;
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION private.workout_exercises_refresh_prs_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private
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

REVOKE ALL ON FUNCTION private.logged_sets_refresh_prs_insert()       FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION private.logged_sets_refresh_prs_delete()       FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION private.logged_sets_refresh_prs_update()       FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION private.workout_exercises_refresh_prs_delete() FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION private.workout_exercises_refresh_prs_update() FROM public, anon, authenticated;

DROP TRIGGER IF EXISTS workout_exercises_prs_delete ON public.workout_exercises;
DROP TRIGGER IF EXISTS workout_exercises_prs_update ON public.workout_exercises;

CREATE TRIGGER workout_exercises_prs_delete
  AFTER DELETE ON public.workout_exercises
  REFERENCING OLD TABLE AS old_rows
  FOR EACH STATEMENT EXECUTE FUNCTION private.workout_exercises_refresh_prs_delete();

CREATE TRIGGER workout_exercises_prs_update
  AFTER UPDATE ON public.workout_exercises
  REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
  FOR EACH STATEMENT EXECUTE FUNCTION private.workout_exercises_refresh_prs_update();

-- ---------------------------------------------------------------------------
-- Dokončení tréninku
-- ---------------------------------------------------------------------------
-- p_exercises = [{exercise_id, exercise_name, note,
--                 sets: [{reps, weight, logged_at}]}]
-- Pořadí cviků i sérií určuje pozice v poli, čísluje je databáze.
-- Opakované odeslání téhož tréninku vrátí uložený řádek a nic znovu
-- nevloží (viz 20261103000000_data_model_review).
--
-- Parametr se jmenuje jinak než dřív (p_sets), CREATE OR REPLACE by
-- přejmenování odmítl — proto DROP + CREATE.
DROP FUNCTION IF EXISTS public.finish_workout(jsonb, jsonb);

CREATE FUNCTION public.finish_workout(
  p_session   jsonb,
  p_exercises jsonb
)
RETURNS workout_sessions
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_id       uuid        := (p_session->>'id')::uuid;
  v_started  timestamptz := (p_session->>'started_at')::timestamptz;
  v_finished timestamptz;
  v_span     int;
  v_row      workout_sessions;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;
  IF v_id IS NULL OR v_started IS NULL THEN
    RAISE EXCEPTION 'Session id and started_at are required'
      USING ERRCODE = '22023';
  END IF;

  -- Rozjeté hodiny zařízení nesmí uložení shodit: hodnoty se srovnají.
  v_finished := GREATEST(
    COALESCE((p_session->>'finished_at')::timestamptz, now()),
    v_started
  );
  v_span := floor(extract(epoch FROM v_finished - v_started))::int;

  INSERT INTO workout_sessions (
    id, user_id, routine_id, routine_name,
    started_at, finished_at, duration_seconds, notes
  )
  VALUES (
    v_id,
    auth.uid(),
    -- Rutina mohla být mezitím smazána; trénink se uloží i bez ní.
    (SELECT r.id FROM routines r
      WHERE r.id = NULLIF(p_session->>'routine_id', '')::uuid),
    p_session->>'routine_name',
    v_started,
    v_finished,
    LEAST(
      GREATEST(COALESCE((p_session->>'duration_seconds')::int, v_span), 0),
      v_span,
      172800
    ),
    NULLIF(btrim(p_session->>'notes'), '')
  )
  ON CONFLICT (id) DO NOTHING
  RETURNING * INTO v_row;

  IF NOT FOUND THEN
    -- Trénink už je uložený. Cizí řádek RLS nevrátí.
    SELECT * INTO v_row FROM workout_sessions WHERE id = v_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Workout session not found' USING ERRCODE = '42501';
    END IF;
    RETURN v_row;
  END IF;

  INSERT INTO workout_exercises (
    session_id, position, exercise_id, exercise_name, note
  )
  SELECT v_id,
         (e.ord - 1)::int,
         e.elem->>'exercise_id',
         e.elem->>'exercise_name',
         NULLIF(btrim(e.elem->>'note'), '')
  FROM jsonb_array_elements(COALESCE(p_exercises, '[]'::jsonb))
       WITH ORDINALITY AS e(elem, ord);

  INSERT INTO logged_sets (
    workout_exercise_id, set_number, reps, weight, logged_at
  )
  SELECT we.id,
         s.ord::int,
         (s.elem->>'reps')::int,
         (s.elem->>'weight')::numeric,
         COALESCE((s.elem->>'logged_at')::timestamptz, v_finished)
  FROM jsonb_array_elements(COALESCE(p_exercises, '[]'::jsonb))
       WITH ORDINALITY AS e(elem, ord)
  JOIN workout_exercises we
    ON we.session_id = v_id AND we.position = (e.ord - 1)::int
  CROSS JOIN LATERAL jsonb_array_elements(COALESCE(e.elem->'sets', '[]'::jsonb))
       WITH ORDINALITY AS s(elem, ord);

  RETURN v_row;
END;
$$;

REVOKE ALL ON FUNCTION public.finish_workout(jsonb, jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.finish_workout(jsonb, jsonb) TO authenticated;

-- ---------------------------------------------------------------------------
-- Statistiky profilu — objem přes workout_exercises
-- ---------------------------------------------------------------------------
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
      WHERE user_id = (select auth.uid())),
    (SELECT COALESCE(sum(duration_seconds), 0) FROM workout_sessions
      WHERE user_id = (select auth.uid())),
    (SELECT COALESCE(sum(ls.weight * ls.reps), 0)
       FROM logged_sets ls
       JOIN workout_exercises we ON we.id = ls.workout_exercise_id
       JOIN workout_sessions ws ON ws.id = we.session_id
      WHERE ws.user_id = (select auth.uid())),
    (SELECT count(*) FROM personal_records
      WHERE user_id = (select auth.uid()));
$$;

REVOKE ALL ON FUNCTION public.get_profile_stats() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_stats() TO authenticated;

-- ===========================================================================
-- Datový slovník
-- ===========================================================================
COMMENT ON TABLE public.workout_exercises IS
  'Cvik v uloženém tréninku. Pořadí určuje position (0, 1, 2…), unikátní v rámci tréninku.';
COMMENT ON COLUMN public.workout_exercises.position IS
  'Pořadí cviku v tréninku od 0 — tak, jak ho uživatel během tréninku seřadil.';
COMMENT ON COLUMN public.workout_exercises.exercise_id IS
  'ID cviku v externím katalogu ExerciseDB (bez cizího klíče — katalog není v databázi).';
COMMENT ON COLUMN public.workout_exercises.exercise_name IS
  'Snímek názvu cviku v době tréninku.';
COMMENT ON COLUMN public.workout_exercises.note IS
  'Poznámka uživatele ke cviku v tomto tréninku; NULL = bez poznámky.';

COMMENT ON TABLE public.logged_sets IS
  'Odcvičená série cviku v tréninku. Pořadí určuje set_number, unikátní v rámci cviku.';
COMMENT ON COLUMN public.logged_sets.set_number IS
  'Pořadí série v rámci cviku od 1.';

COMMENT ON FUNCTION private.refresh_personal_records(uuid, text[]) IS
  'Přepočítá osobní rekordy uživatele z logged_sets (p_exercises NULL = všechny cviky). Volají ji jen triggery.';
COMMENT ON FUNCTION private.workout_exercises_refresh_prs_delete() IS
  'Trigger: po smazání cviku z tréninku přepočítá rekordy dotčených cviků.';
COMMENT ON FUNCTION private.workout_exercises_refresh_prs_update() IS
  'Trigger: po změně cviku v tréninku přepočítá rekordy dotčených cviků.';
COMMENT ON FUNCTION public.finish_workout(jsonb, jsonb) IS
  'Uloží dokončený trénink s cviky a sériemi v jedné transakci. Opakované volání nic nezdvojí.';

NOTIFY pgrst, 'reload schema';
