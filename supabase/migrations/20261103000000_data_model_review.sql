-- Úpravy datového modelu po nezávislé kontrole (2026-11-03).
--
--  1. Plán sérií rutiny ve vlastní tabulce místo JSONB (1. normální forma,
--     stejné kontroly hodnot jako u odcvičených sérií).
--  2. Jednoznačné pořadí cviků v rutině a sérií v tréninku (UNIQUE).
--  3. Každý uložený trénink je dokončený: finished_at a duration_seconds
--     NOT NULL, délka nesmí přesáhnout dobu mezi začátkem a koncem.
--  4. finish_workout: souběžné opakované odeslání už série nezdvojí.
--  5. Odstranění nepoužívaného routines.description, srozumitelné názvy
--     sloupců osobních rekordů.
--  6. is_username_available bere uživatele z přihlášení, ne od klienta.
--  7. Popis tabulek a sloupců přímo ve schématu (COMMENT ON).
--
-- Migraci jde spustit opakovaně (SQL editor Supabase): každý krok buď
-- kontroluje aktuální stav, nebo je napsaný jako DROP … IF EXISTS + CREATE.

-- ===========================================================================
-- 1. Plán sérií rutiny: routine_exercise_sets
-- ===========================================================================
CREATE TABLE IF NOT EXISTS public.routine_exercise_sets (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  routine_exercise_id uuid NOT NULL
    REFERENCES public.routine_exercises(id) ON DELETE CASCADE,
  set_index           int NOT NULL,
  reps                int,
  weight              numeric(6,2),
  CONSTRAINT routine_exercise_sets_position_key
    UNIQUE (routine_exercise_id, set_index),
  CONSTRAINT routine_exercise_sets_set_index_range
    CHECK (set_index BETWEEN 0 AND 99),
  CONSTRAINT routine_exercise_sets_reps_range
    CHECK (reps IS NULL OR reps BETWEEN 0 AND 999),
  CONSTRAINT routine_exercise_sets_weight_range
    CHECK (weight IS NULL OR weight BETWEEN 0 AND 1000)
);
-- Index pro cizí klíč tvoří UNIQUE výše (routine_exercise_id je první).

-- Převod existujících plánů z JSONB. Hodnoty mimo povolený rozsah se
-- převedou na NULL (prázdné pole v editoru), série nad 100 se zahodí —
-- stejný limit měla kontrola routine_exercises_sets_shape. ID sérií se
-- generují nová: v JSON nebyla vždy UUID a mezi rutinami se opakovala.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name   = 'routine_exercises'
      AND column_name  = 'sets'
  ) THEN
    INSERT INTO public.routine_exercise_sets
      (routine_exercise_id, set_index, reps, weight)
    SELECT
      re.id,
      (s.ord - 1)::int,
      CASE WHEN jsonb_typeof(s.elem -> 'reps') = 'number'
            AND (s.elem ->> 'reps')::numeric BETWEEN 0 AND 999
           THEN round((s.elem ->> 'reps')::numeric)::int
      END,
      CASE WHEN jsonb_typeof(s.elem -> 'weight') = 'number'
            AND (s.elem ->> 'weight')::numeric BETWEEN 0 AND 1000
           THEN round((s.elem ->> 'weight')::numeric, 2)
      END
    FROM public.routine_exercises re
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(re.sets) = 'array' THEN re.sets
           ELSE '[]'::jsonb END
    ) WITH ORDINALITY AS s(elem, ord)
    WHERE s.ord <= 100;

    ALTER TABLE public.routine_exercises DROP COLUMN sets;
  END IF;
END;
$$;

ALTER TABLE public.routine_exercise_sets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users see own routine sets"    ON public.routine_exercise_sets;
DROP POLICY IF EXISTS "Users insert own routine sets" ON public.routine_exercise_sets;
DROP POLICY IF EXISTS "Users update own routine sets" ON public.routine_exercise_sets;
DROP POLICY IF EXISTS "Users delete own routine sets" ON public.routine_exercise_sets;
CREATE POLICY "Users see own routine sets" ON public.routine_exercise_sets
  FOR SELECT TO authenticated USING (EXISTS (
    SELECT 1 FROM public.routine_exercises re
    JOIN public.routines r ON r.id = re.routine_id
    WHERE re.id = routine_exercise_id AND r.user_id = (select auth.uid())));
CREATE POLICY "Users insert own routine sets" ON public.routine_exercise_sets
  FOR INSERT TO authenticated WITH CHECK (EXISTS (
    SELECT 1 FROM public.routine_exercises re
    JOIN public.routines r ON r.id = re.routine_id
    WHERE re.id = routine_exercise_id AND r.user_id = (select auth.uid())));
CREATE POLICY "Users update own routine sets" ON public.routine_exercise_sets
  FOR UPDATE TO authenticated USING (EXISTS (
    SELECT 1 FROM public.routine_exercises re
    JOIN public.routines r ON r.id = re.routine_id
    WHERE re.id = routine_exercise_id AND r.user_id = (select auth.uid())));
CREATE POLICY "Users delete own routine sets" ON public.routine_exercise_sets
  FOR DELETE TO authenticated USING (EXISTS (
    SELECT 1 FROM public.routine_exercises re
    JOIN public.routines r ON r.id = re.routine_id
    WHERE re.id = routine_exercise_id AND r.user_id = (select auth.uid())));

REVOKE ALL ON public.routine_exercise_sets FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.routine_exercise_sets TO authenticated;

-- ===========================================================================
-- 2. Jednoznačné pořadí
-- ===========================================================================
-- Cviky v rutině: rutiny s duplicitním order_index se přečíslují 0, 1, 2…
-- se zachováním dosavadního pořadí. (Jen ty — jakmile UNIQUE existuje,
-- žádné duplicity nejsou a opakované spuštění nic nemění.)
WITH ranked AS (
  SELECT id,
         (row_number() OVER (PARTITION BY routine_id
                             ORDER BY order_index, id) - 1)::int AS pos
  FROM public.routine_exercises
  WHERE routine_id IN (
    SELECT routine_id FROM public.routine_exercises
    GROUP BY routine_id, order_index
    HAVING count(*) > 1
  )
)
UPDATE public.routine_exercises re
SET order_index = ranked.pos
FROM ranked
WHERE ranked.id = re.id
  AND re.order_index <> ranked.pos;

ALTER TABLE public.routine_exercises
  DROP CONSTRAINT IF EXISTS routine_exercises_position_key,
  ADD CONSTRAINT routine_exercises_position_key UNIQUE (routine_id, order_index);
-- Stejné sloupce pokrývá nový UNIQUE index.
DROP INDEX IF EXISTS public.idx_routine_exercises_routine_id;

-- Série v tréninku. Tréninky uložené před sloupcem exercise_order mají
-- všude 0 — cviky se očíslují podle toho, kdy se jejich první série
-- zalogovala (při shodě podle ID cviku).
WITH legacy AS (
  SELECT session_id
  FROM public.logged_sets
  GROUP BY session_id
  HAVING max(exercise_order) = 0 AND count(DISTINCT exercise_id) > 1
),
ranked AS (
  SELECT ls.session_id,
         ls.exercise_id,
         (row_number() OVER (PARTITION BY ls.session_id
                             ORDER BY min(ls.logged_at), ls.exercise_id) - 1)::int AS pos
  FROM public.logged_sets ls
  JOIN legacy USING (session_id)
  GROUP BY ls.session_id, ls.exercise_id
)
UPDATE public.logged_sets ls
SET exercise_order = ranked.pos
FROM ranked
WHERE ls.session_id  = ranked.session_id
  AND ls.exercise_id = ranked.exercise_id
  AND ls.exercise_order <> ranked.pos;

-- Pokud stará data obsahují stejný cvik dvakrát v jednom tréninku,
-- omezení se nevytvoří a migrace to jen ohlásí (nová data jsou vždy
-- v pořádku — číslování dělá klient i RPC).
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'logged_sets_position_key'
      AND conrelid = 'public.logged_sets'::regclass
  ) THEN
    ALTER TABLE public.logged_sets
      ADD CONSTRAINT logged_sets_position_key
      UNIQUE (session_id, exercise_order, set_number);
  END IF;
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'logged_sets_position_key not created: duplicate sets in old sessions';
END;
$$;

-- Index pro cizí klíč session_id pokrývá nový UNIQUE index (je první).
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'logged_sets_position_key'
      AND conrelid = 'public.logged_sets'::regclass
  ) THEN
    DROP INDEX IF EXISTS public.idx_logged_sets_session_id;
  END IF;
END;
$$;

-- ===========================================================================
-- 3. Uložený trénink je vždy dokončený
-- ===========================================================================
-- Aplikace zakládá session až při dokončení (finish_workout). Nedokončené
-- řádky jsou pozůstatek starší verze a nikde se nezobrazovaly.
DELETE FROM public.workout_sessions WHERE finished_at IS NULL;

UPDATE public.workout_sessions
SET duration_seconds = LEAST(
      GREATEST(floor(extract(epoch FROM finished_at - started_at))::int, 0),
      172800)
WHERE duration_seconds IS NULL;

-- Délka je čistý čas tréninku a nemůže být delší než doba od začátku
-- do konce. Starší řádky, kde to neplatilo (posunuté hodiny), se zkrátí.
UPDATE public.workout_sessions
SET duration_seconds = GREATEST(floor(extract(epoch FROM finished_at - started_at))::int, 0)
WHERE duration_seconds > extract(epoch FROM finished_at - started_at);

ALTER TABLE public.workout_sessions
  ALTER COLUMN finished_at      SET NOT NULL,
  ALTER COLUMN duration_seconds SET NOT NULL;

ALTER TABLE public.workout_sessions
  DROP CONSTRAINT IF EXISTS workout_sessions_finished_after_start,
  ADD CONSTRAINT workout_sessions_finished_after_start
    CHECK (finished_at >= started_at),
  DROP CONSTRAINT IF EXISTS workout_sessions_duration_within_span,
  ADD CONSTRAINT workout_sessions_duration_within_span
    CHECK (duration_seconds <= extract(epoch FROM finished_at - started_at));

-- ===========================================================================
-- 5. Úklid a názvy
-- ===========================================================================
-- Popis rutiny aplikace nikdy nezapisovala ani nezobrazovala.
ALTER TABLE public.routines
  DROP CONSTRAINT IF EXISTS routines_description_length,
  DROP COLUMN IF EXISTS description;

-- Od přechodu na 1RM nejde o dvě nezávislá maxima, ale o váhu
-- a opakování jedné konkrétní série.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns
             WHERE table_schema = 'public' AND table_name = 'personal_records'
               AND column_name = 'max_weight') THEN
    ALTER TABLE public.personal_records RENAME COLUMN max_weight TO weight;
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.columns
             WHERE table_schema = 'public' AND table_name = 'personal_records'
               AND column_name = 'max_reps') THEN
    ALTER TABLE public.personal_records RENAME COLUMN max_reps TO reps;
  END IF;
END;
$$;

-- ===========================================================================
-- Funkce
-- ===========================================================================

-- Přepočet osobních rekordů (viz 20261021020000_schema_review) s novými
-- názvy sloupců. logged_at je NOT NULL, záložní časy už nejsou potřeba.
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
      ls.logged_at AS achieved_at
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

REVOKE ALL ON FUNCTION public.refresh_personal_records(uuid, text[])
  FROM public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Dokončení tréninku
-- ---------------------------------------------------------------------------
-- Session vzniká až tady, vždy jako dokončená. Opakované odeslání téhož
-- tréninku (klient nedostal odpověď) vrátí uložený řádek a série znovu
-- nevloží — i když obě volání běží souběžně: druhý INSERT počká na
-- unikátním klíči, až první skončí, a ON CONFLICT DO NOTHING ho přeskočí.
CREATE OR REPLACE FUNCTION public.finish_workout(
  p_session jsonb,
  p_sets    jsonb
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

  -- Konec nesmí být před začátkem a délka nesmí přesáhnout dobu mezi
  -- nimi. Rozjeté hodiny zařízení ale nesmí uložení tréninku shodit,
  -- proto se hodnoty srovnají, místo aby se odmítly.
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

  INSERT INTO logged_sets (
    id, session_id, exercise_id, exercise_name, exercise_order,
    set_number, reps, weight, logged_at
  )
  SELECT
    gen_random_uuid(), v_id, s.exercise_id, s.exercise_name,
    COALESCE(s.exercise_order, 0),
    s.set_number, s.reps, s.weight, COALESCE(s.logged_at, v_finished)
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

REVOKE ALL ON FUNCTION public.finish_workout(jsonb, jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.finish_workout(jsonb, jsonb) TO authenticated;

-- ---------------------------------------------------------------------------
-- Uložení rutiny (založení i úprava)
-- ---------------------------------------------------------------------------
-- Cviky i série rutiny se nahradí celé. Pořadí cviků určuje order_index
-- (bez něj pozice v poli), série se číslují podle pozice v poli "sets".
-- Neplatné ID cviku (starší klient generoval ID z času) se nahradí UUID.
CREATE OR REPLACE FUNCTION public.save_routine(
  p_routine   jsonb,
  p_exercises jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  v_id    uuid := (p_routine->>'id')::uuid;
  v_ex    record;
  v_ex_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501';
  END IF;

  INSERT INTO routines (id, user_id, name, created_at)
  VALUES (
    v_id,
    auth.uid(),
    p_routine->>'name',
    COALESCE((p_routine->>'created_at')::timestamptz, now())
  )
  ON CONFLICT (id) DO UPDATE
    SET name = EXCLUDED.name
    WHERE routines.user_id = auth.uid();

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Routine not found' USING ERRCODE = '42501';
  END IF;

  -- Série se smažou kaskádou.
  DELETE FROM routine_exercises WHERE routine_id = v_id;

  FOR v_ex IN
    SELECT x.elem,
           (row_number() OVER (
              ORDER BY (x.elem->>'order_index')::int NULLS LAST, x.ord
            ) - 1)::int AS pos
    FROM jsonb_array_elements(COALESCE(p_exercises, '[]'::jsonb))
         WITH ORDINALITY AS x(elem, ord)
    ORDER BY pos
  LOOP
    INSERT INTO routine_exercises (
      id, routine_id, exercise_id, exercise_name, exercise_gif_url, order_index
    )
    VALUES (
      CASE
        WHEN v_ex.elem->>'id' ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        THEN (v_ex.elem->>'id')::uuid
        ELSE gen_random_uuid()
      END,
      v_id,
      v_ex.elem->>'exercise_id',
      v_ex.elem->>'exercise_name',
      v_ex.elem->>'exercise_gif_url',
      v_ex.pos
    )
    RETURNING id INTO v_ex_id;

    INSERT INTO routine_exercise_sets (routine_exercise_id, set_index, reps, weight)
    SELECT v_ex_id,
           (s.ord - 1)::int,
           (s.elem->>'reps')::int,
           (s.elem->>'weight')::numeric
    FROM jsonb_array_elements(
           CASE WHEN jsonb_typeof(v_ex.elem->'sets') = 'array'
                THEN v_ex.elem->'sets' ELSE '[]'::jsonb END
         ) WITH ORDINALITY AS s(elem, ord);
  END LOOP;

  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.save_routine(jsonb, jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.save_routine(jsonb, jsonb) TO authenticated;

-- ---------------------------------------------------------------------------
-- Statistiky profilu
-- ---------------------------------------------------------------------------
-- Každý uložený trénink je dokončený, filtr na finished_at odpadá — objem
-- se tak počítá ze stejných tréninků jako počet a celková doba.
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
       JOIN workout_sessions ws ON ws.id = ls.session_id
      WHERE ws.user_id = (select auth.uid())),
    (SELECT count(*) FROM personal_records
      WHERE user_id = (select auth.uid()));
$$;

REVOKE ALL ON FUNCTION public.get_profile_stats() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_stats() TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. Dostupnost uživatelského jména
-- ---------------------------------------------------------------------------
-- Vlastní profil se z kontroly vynechá podle přihlášení. Dřív funkce
-- věřila ID, které poslal klient.
DROP FUNCTION IF EXISTS public.is_username_available(text, uuid);

CREATE OR REPLACE FUNCTION public.is_username_available(check_username text)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE lower(username) = lower(check_username)
      AND id IS DISTINCT FROM auth.uid()
  );
$$;

REVOKE ALL ON FUNCTION public.is_username_available(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.is_username_available(text) TO authenticated;

-- ===========================================================================
-- 7. Datový slovník
-- ===========================================================================
-- Denormalizace je záměrná a popsaná u sloupců: katalog cviků je externí
-- API (ExerciseDB), takže název a obrázek cviku se ukládají jako snímek
-- v době uložení. Historie tréninku má ukazovat to, co uživatel cvičil,
-- i když se katalog nebo rutina později změní či smaže.

COMMENT ON TABLE public.profiles IS
  'Uživatelský profil, 1:1 k auth.users. Zakládá ho trigger on_auth_user_created.';
COMMENT ON COLUMN public.profiles.username IS
  'Veřejné jméno, 3–20 znaků [a-zA-Z0-9_], unikátní bez ohledu na velikost písmen.';

COMMENT ON TABLE public.routines IS
  'Šablona tréninku (rutina) uživatele.';
COMMENT ON COLUMN public.routines.updated_at IS
  'Čas poslední úpravy, nastavuje trigger routines_updated_at.';

COMMENT ON TABLE public.routine_exercises IS
  'Cvik v rutině. Pořadí určuje order_index (0, 1, 2…), unikátní v rámci rutiny.';
COMMENT ON COLUMN public.routine_exercises.exercise_id IS
  'ID cviku v externím katalogu ExerciseDB (bez cizího klíče — katalog není v databázi).';
COMMENT ON COLUMN public.routine_exercises.exercise_name IS
  'Snímek názvu cviku z katalogu v době přidání do rutiny.';
COMMENT ON COLUMN public.routine_exercises.exercise_gif_url IS
  'Snímek URL náhledu cviku z katalogu.';

COMMENT ON TABLE public.routine_exercise_sets IS
  'Plánovaná série cviku v rutině. Při spuštění tréninku se z ní předvyplní řádek série.';
COMMENT ON COLUMN public.routine_exercise_sets.set_index IS
  'Pořadí série v rámci cviku od 0.';
COMMENT ON COLUMN public.routine_exercise_sets.reps IS
  'Plánovaný počet opakování; NULL = nevyplněno.';
COMMENT ON COLUMN public.routine_exercise_sets.weight IS
  'Plánovaná váha v kg (aplikace ji případně zobrazuje v lb); NULL = bez váhy.';

COMMENT ON TABLE public.workout_sessions IS
  'Dokončený trénink. Zakládá ho RPC finish_workout až při dokončení, proto je finished_at vždy vyplněný.';
COMMENT ON COLUMN public.workout_sessions.routine_id IS
  'Rutina, ze které trénink vznikl; po smazání rutiny NULL.';
COMMENT ON COLUMN public.workout_sessions.routine_name IS
  'Snímek názvu rutiny v době tréninku — zůstává i po přejmenování či smazání rutiny.';
COMMENT ON COLUMN public.workout_sessions.duration_seconds IS
  'Čistá délka tréninku podle stopek aplikace v sekundách; nejvýš finished_at − started_at.';

COMMENT ON TABLE public.logged_sets IS
  'Odcvičená série. Pozice v tréninku je (exercise_order, set_number), unikátní v rámci tréninku.';
COMMENT ON COLUMN public.logged_sets.exercise_order IS
  'Pořadí cviku v tréninku od 0.';
COMMENT ON COLUMN public.logged_sets.set_number IS
  'Pořadí série v rámci cviku od 1.';
COMMENT ON COLUMN public.logged_sets.exercise_name IS
  'Snímek názvu cviku v době tréninku.';
COMMENT ON COLUMN public.logged_sets.weight IS
  'Váha v kg; NULL = cvik s vlastní vahou.';
COMMENT ON COLUMN public.logged_sets.logged_at IS
  'Čas, kdy uživatel sérii odškrtl jako hotovou.';

COMMENT ON TABLE public.personal_records IS
  'Osobní rekord cviku = série s nejvyšším odhadem 1RM. Odvozená tabulka: počítá ji výhradně refresh_personal_records z logged_sets, klient ji jen čte.';
COMMENT ON COLUMN public.personal_records.weight IS
  'Váha rekordní série v kg.';
COMMENT ON COLUMN public.personal_records.reps IS
  'Opakování rekordní série.';
COMMENT ON COLUMN public.personal_records.estimated_1rm IS
  'Odhad 1RM podle Epleyho vzorce; NULL u cviků bez váhy (rekordem je pak nejvíc opakování).';
COMMENT ON COLUMN public.personal_records.session_id IS
  'Trénink, ve kterém rekord padl.';
COMMENT ON COLUMN public.personal_records.achieved_at IS
  'Čas rekordní série (logged_sets.logged_at).';

NOTIFY pgrst, 'reload schema';
