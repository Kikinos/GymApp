-- Poznámka ke cviku patří k uživateli a cviku, ne k jednomu tréninku
-- (2026-11-18).
--
-- Poznámka je „návod pro příště“ (nastavení stroje, úchop…): ukáže se
-- v každém tréninku s tímto cvikem i v detailu cviku. V historii tréninků
-- se nezobrazuje, proto workout_exercises.note odpadá.
--
--  1. Tabulka exercise_notes (user_id, exercise_id) → note.
--  2. Převod: z poznámek v workout_exercises se u každého cviku vezme
--     ta z nejnovějšího tréninku.
--  3. Smazání workout_exercises.note; finish_workout poznámku neukládá.
--
-- Spustit jde opakovaně.

-- ===========================================================================
-- 1. Tabulka exercise_notes
-- ===========================================================================
CREATE TABLE IF NOT EXISTS public.exercise_notes (
  user_id     uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  exercise_id text NOT NULL,
  note        text NOT NULL,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT exercise_notes_pkey PRIMARY KEY (user_id, exercise_id),
  CONSTRAINT exercise_notes_exercise_id_length
    CHECK (char_length(exercise_id) BETWEEN 1 AND 100),
  CONSTRAINT exercise_notes_note_length
    CHECK (char_length(note) BETWEEN 1 AND 1000)
);
-- Index pro cizí klíč user_id tvoří primární klíč (user_id je první).

ALTER TABLE public.exercise_notes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users see own exercise notes"    ON public.exercise_notes;
DROP POLICY IF EXISTS "Users insert own exercise notes" ON public.exercise_notes;
DROP POLICY IF EXISTS "Users update own exercise notes" ON public.exercise_notes;
DROP POLICY IF EXISTS "Users delete own exercise notes" ON public.exercise_notes;
CREATE POLICY "Users see own exercise notes" ON public.exercise_notes
  FOR SELECT TO authenticated USING ((select auth.uid()) = user_id);
CREATE POLICY "Users insert own exercise notes" ON public.exercise_notes
  FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "Users update own exercise notes" ON public.exercise_notes
  FOR UPDATE TO authenticated
  USING ((select auth.uid()) = user_id)
  WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "Users delete own exercise notes" ON public.exercise_notes
  FOR DELETE TO authenticated USING ((select auth.uid()) = user_id);

REVOKE ALL ON public.exercise_notes FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.exercise_notes TO authenticated;

DROP TRIGGER IF EXISTS exercise_notes_updated_at ON public.exercise_notes;
CREATE TRIGGER exercise_notes_updated_at
  BEFORE UPDATE ON public.exercise_notes
  FOR EACH ROW EXECUTE FUNCTION private.update_updated_at();

-- ===========================================================================
-- 2. + 3. Převod poznámek z tréninků a smazání sloupce
-- ===========================================================================
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name   = 'workout_exercises'
      AND column_name  = 'note'
  ) THEN
    INSERT INTO public.exercise_notes (user_id, exercise_id, note, updated_at)
    SELECT DISTINCT ON (ws.user_id, we.exercise_id)
           ws.user_id, we.exercise_id, we.note, ws.finished_at
    FROM public.workout_exercises we
    JOIN public.workout_sessions ws ON ws.id = we.session_id
    WHERE we.note IS NOT NULL
    ORDER BY ws.user_id, we.exercise_id, ws.started_at DESC, we.position DESC
    ON CONFLICT (user_id, exercise_id) DO NOTHING;

    -- S ním zmizí i omezení workout_exercises_note_length.
    ALTER TABLE public.workout_exercises DROP COLUMN note;
  END IF;
END;
$$;

-- ===========================================================================
-- finish_workout bez poznámky
-- ===========================================================================
-- p_exercises = [{exercise_id, exercise_name, sets: [{reps, weight, logged_at}]}]
-- (případný klíč "note" od starší verze aplikace se ignoruje).
CREATE OR REPLACE FUNCTION public.finish_workout(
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

  INSERT INTO workout_exercises (session_id, position, exercise_id, exercise_name)
  SELECT v_id,
         (e.ord - 1)::int,
         e.elem->>'exercise_id',
         e.elem->>'exercise_name'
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

-- ===========================================================================
-- Datový slovník
-- ===========================================================================
COMMENT ON TABLE public.exercise_notes IS
  'Poznámka uživatele ke cviku (nastavení stroje, úchop…). Jedna na cvik, zobrazuje se v každém tréninku s tímto cvikem.';
COMMENT ON COLUMN public.exercise_notes.exercise_id IS
  'ID cviku v externím katalogu ExerciseDB (bez cizího klíče — katalog není v databázi).';
COMMENT ON COLUMN public.exercise_notes.note IS
  'Text poznámky, 1–1000 znaků; prázdnou poznámku aplikace smaže.';
COMMENT ON COLUMN public.exercise_notes.updated_at IS
  'Čas poslední úpravy, nastavuje trigger exercise_notes_updated_at.';
COMMENT ON TABLE public.workout_exercises IS
  'Cvik v uloženém tréninku. Pořadí určuje position (0, 1, 2…), unikátní v rámci tréninku. Poznámky ke cviku jsou v exercise_notes.';

NOTIFY pgrst, 'reload schema';
