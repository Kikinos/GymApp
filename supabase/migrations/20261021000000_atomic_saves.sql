-- Atomické ukládání tréninku a rutiny.
--
-- Klient dřív ukládal po částech několika samostatnými požadavky:
--   * trénink: UPDATE workout_sessions, pak INSERT logged_sets,
--   * rutina:  UPDATE routines, DELETE routine_exercises, INSERT routine_exercises.
-- Když spojení spadlo mezi kroky, zůstal trénink „dokončený" bez sérií,
-- nebo rutina úplně bez cviků. Každá funkce níže běží jako jedna transakce:
-- buď se uloží všechno, nebo nic.
--
-- SECURITY INVOKER (výchozí): funkce běží s právy volajícího, takže platí
-- všechny RLS politiky stejně jako u přímých dotazů z klienta.

-- ---------------------------------------------------------------------------
-- Dokončení tréninku
-- ---------------------------------------------------------------------------
-- Session se založí, pokud ještě neexistuje — trénink spuštěný offline
-- se tak uloží až při dokončení. Opakované volání (klient nedostal odpověď
-- a zkusí to znovu) série nezdvojí: už dokončený trénink se jen vrátí.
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
    -- Rutina mohla být mezitím smazána; trénink se uloží i bez ní.
    (SELECT r.id FROM routines r
      WHERE r.id = (p_session->>'routine_id')::uuid),
    p_session->>'routine_name',
    (p_session->>'started_at')::timestamptz,
    COALESCE((p_session->>'finished_at')::timestamptz, now()),
    (p_session->>'duration_seconds')::int,
    p_session->>'notes'
  )
  ON CONFLICT (id) DO UPDATE
    SET finished_at      = EXCLUDED.finished_at,
        duration_seconds = EXCLUDED.duration_seconds,
        notes            = EXCLUDED.notes
    WHERE workout_sessions.user_id = auth.uid()
  RETURNING * INTO v_row;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Workout session not found' USING ERRCODE = '42501';
  END IF;

  INSERT INTO logged_sets (
    id, session_id, exercise_id, exercise_name,
    set_number, reps, weight, rpe, logged_at
  )
  SELECT
    gen_random_uuid(), v_id, s.exercise_id, s.exercise_name,
    s.set_number, s.reps, s.weight, s.rpe, COALESCE(s.logged_at, now())
  FROM jsonb_to_recordset(COALESCE(p_sets, '[]'::jsonb)) AS s(
    exercise_id   text,
    exercise_name text,
    set_number    int,
    reps          int,
    weight        numeric,
    rpe           int,
    logged_at     timestamptz
  );

  RETURN v_row;
END;
$$;

REVOKE ALL ON FUNCTION public.finish_workout(jsonb, jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.finish_workout(jsonb, jsonb) TO authenticated;

-- ---------------------------------------------------------------------------
-- Uložení rutiny (založení i úprava)
-- ---------------------------------------------------------------------------
-- Cviky rutiny se nahradí celé. Neplatné ID cviku (starší klient generoval
-- ID z času) se nahradí novým UUID místo pádu celého uložení.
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
    order_index, sets, default_sets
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
    COALESCE(e.sets, '[]'::jsonb),
    COALESCE(e.default_sets, 1)
  FROM jsonb_to_recordset(COALESCE(p_exercises, '[]'::jsonb)) AS e(
      id               text,
      exercise_id      text,
      exercise_name    text,
      exercise_gif_url text,
      order_index      int,
      sets             jsonb,
      default_sets     int
    );

  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.save_routine(jsonb, jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.save_routine(jsonb, jsonb) TO authenticated;

NOTIFY pgrst, 'reload schema';
