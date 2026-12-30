-- Kontrola datové struktury PRogress proti živé databázi.
--
-- Spuštění: Supabase → SQL Editor → vložit celý soubor → Run.
-- Výsledek je tabulka kontrol (ok = true/false). Nic se neukládá:
--   * strukturu čte jen ze systémového katalogu,
--   * ukládání přes RPC zkouší jako přihlášený uživatel uvnitř bloku,
--     který na konci vyvolá chybu, takže se všechny jeho změny vrátí.
-- Žádná funkce se nevolá rolí, která na ni nemá právo (na Supabase
-- image 17.6.1.106 by to shodilo databázi, viz supabase/postgres#2366).
--
-- Potřebuje aspoň jeden existující profil (registrovaného uživatele).

DROP TABLE IF EXISTS pg_temp._check;
CREATE TEMP TABLE _check (
  n      serial,
  ok     boolean,
  test   text,
  detail text
);

-- ---------------------------------------------------------------------------
-- Struktura
-- ---------------------------------------------------------------------------
INSERT INTO _check (ok, test, detail)
SELECT ok, test, detail FROM (VALUES
  (NOT EXISTS (SELECT 1 FROM information_schema.columns
               WHERE table_schema = 'public'
                 AND (table_name, column_name) IN (
                   ('routine_exercises', 'sets'), ('routines', 'description'),
                   ('personal_records', 'max_weight'), ('personal_records', 'max_reps'),
                   ('logged_sets', 'rpe'), ('routine_exercises', 'default_sets'),
                   ('logged_sets', 'session_id'), ('logged_sets', 'exercise_id'),
                   ('logged_sets', 'exercise_name'), ('logged_sets', 'exercise_order'),
                   ('workout_exercises', 'note'))),
   'odstraněné sloupce už neexistují', NULL::text),

  ((SELECT count(*) FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'personal_records'
      AND column_name IN ('weight', 'reps', 'estimated_1rm', 'session_id')) = 4,
   'personal_records: weight, reps, estimated_1rm, session_id', NULL),

  ((SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
      AND c.relname IN ('profiles', 'routines', 'routine_exercises', 'routine_exercise_sets',
                        'workout_sessions', 'workout_exercises', 'logged_sets',
                        'personal_records', 'exercise_notes')) = 9,
   'RLS zapnuté na všech 9 tabulkách', NULL),

  ((SELECT count(*) FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'routine_exercise_sets') = 4,
   'routine_exercise_sets: 4 politiky RLS', NULL),

  (NOT has_table_privilege('anon', 'public.routine_exercise_sets', 'SELECT'),
   'routine_exercise_sets: anon nemá přístup', NULL),

  ((SELECT count(*) FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'workout_exercises') = 4
     AND (SELECT count(*) FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'logged_sets'
            AND (qual LIKE '%workout_exercises%' OR with_check LIKE '%workout_exercises%')) = 4,
   'workout_exercises a logged_sets: 4 politiky RLS přes trénink', NULL),

  ((SELECT count(*) FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'exercise_notes'
      AND (qual LIKE '%auth.uid()%' OR with_check LIKE '%auth.uid()%')) = 4,
   'exercise_notes: 4 politiky RLS podle přihlášeného uživatele', NULL),

  ((SELECT is_nullable = 'NO' FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'logged_sets'
      AND column_name = 'workout_exercise_id'),
   'logged_sets.workout_exercise_id NOT NULL', NULL),

  ((SELECT bool_and(is_nullable = 'NO') FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'workout_sessions'
      AND column_name IN ('finished_at', 'duration_seconds', 'started_at')),
   'workout_sessions: časy a délka NOT NULL', NULL),

  ((SELECT count(*) FROM pg_constraint
    WHERE conname IN ('logged_sets_position_key', 'routine_exercises_position_key',
                      'routine_exercise_sets_position_key',
                      'workout_exercises_position_key')) = 4,
   'UNIQUE pořadí (cviky a série v rutině, cviky a série v tréninku)',
   (SELECT string_agg(x, ', ') FROM unnest(ARRAY['logged_sets_position_key',
      'routine_exercises_position_key', 'routine_exercise_sets_position_key',
      'workout_exercises_position_key']) x
    WHERE NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = x))),

  (to_regclass('public.profiles_username_lower_key') IS NOT NULL,
   'jméno unikátní bez ohledu na velikost písmen', NULL),

  ((SELECT count(*) FROM pg_constraint
    WHERE conname IN ('workout_sessions_finished_after_start',
                      'workout_sessions_duration_within_span',
                      'workout_sessions_duration_range', 'logged_sets_reps_range',
                      'logged_sets_weight_range', 'routine_exercise_sets_reps_range',
                      'routine_exercise_sets_weight_range', 'profiles_username_format',
                      'routines_name_length', 'workout_exercises_position_range',
                      'workout_exercises_exercise_id_length',
                      'workout_exercises_exercise_name_length',
                      'exercise_notes_note_length')) = 13,
   'kontroly hodnot (CHECK) existují', NULL),

  (NOT EXISTS (SELECT 1 FROM pg_constraint
               WHERE connamespace = 'public'::regnamespace AND NOT convalidated),
   'všechna omezení ověřená i nad starými daty',
   (SELECT string_agg(conrelid::regclass || '.' || conname, ', ') FROM pg_constraint
    WHERE connamespace = 'public'::regnamespace AND NOT convalidated)),

  (to_regclass('public.idx_routine_exercises_routine_id') IS NULL
     AND to_regclass('public.idx_logged_sets_session_id') IS NULL
     AND to_regclass('public.idx_logged_sets_exercise') IS NULL,
   'nadbytečné indexy odstraněné', NULL),

  (to_regclass('public.idx_workout_exercises_exercise') IS NOT NULL,
   'index pro historii cviku (workout_exercises.exercise_id)', NULL),

  ((SELECT count(*) FROM pg_description d
    JOIN pg_class c ON c.oid = d.objoid AND d.classoid = 'pg_class'::regclass
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public') >= 34,
   'datový slovník (COMMENT ON)',
   (SELECT count(*)::text || ' popisů' FROM pg_description d
    JOIN pg_class c ON c.oid = d.objoid AND d.classoid = 'pg_class'::regclass
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'))
) AS t(ok, test, detail);

-- ---------------------------------------------------------------------------
-- Funkce, práva, triggery
-- ---------------------------------------------------------------------------
INSERT INTO _check (ok, test, detail)
SELECT ok, test, detail FROM (VALUES
  (to_regprocedure('public.is_username_available(text)') IS NULL
     AND to_regprocedure('public.is_username_available(text,uuid)') IS NULL,
   'is_username_available odstraněna (jméno hlídá unikátní index)', NULL::text),

  ((SELECT bool_and(to_regprocedure('private.' || f) IS NOT NULL
                    AND to_regprocedure('public.' || f) IS NULL
                    AND NOT has_function_privilege('anon', 'private.' || f, 'EXECUTE')
                    AND NOT has_function_privilege('authenticated', 'private.' || f, 'EXECUTE'))
    FROM unnest(ARRAY['refresh_personal_records(uuid,text[])',
                      'logged_sets_refresh_prs_insert()', 'logged_sets_refresh_prs_delete()',
                      'logged_sets_refresh_prs_update()', 'workout_sessions_refresh_prs_delete()',
                      'workout_exercises_refresh_prs_delete()',
                      'workout_exercises_refresh_prs_update()',
                      'handle_new_user()', 'update_updated_at()']) f),
   'interní funkce (9) jen ve schématu private, bez práv pro klienta', NULL),

  ((SELECT bool_and(has_function_privilege('authenticated', f, 'EXECUTE')
                    AND NOT has_function_privilege('anon', f, 'EXECUTE'))
    FROM unnest(ARRAY['public.finish_workout(jsonb,jsonb)', 'public.save_routine(jsonb,jsonb)',
                      'public.get_profile_stats()']) f),
   'RPC: přihlášený smí, anon ne', NULL),

  -- Totéž hlídá Supabase Security Advisor (lint 0028/0029). Jedinou
  -- záměrnou výjimkou je smazání vlastního účtu (zapisuje do auth.users).
  (NOT EXISTS (
     SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'public' AND p.prosecdef AND p.proname <> 'delete_account'
       AND (has_function_privilege('anon', p.oid, 'EXECUTE')
            OR has_function_privilege('authenticated', p.oid, 'EXECUTE'))),
   'žádná jiná SECURITY DEFINER funkce v API než delete_account (Advisor 0028/0029)',
   (SELECT string_agg(p.proname, ', ') FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prosecdef AND p.proname <> 'delete_account'
      AND (has_function_privilege('anon', p.oid, 'EXECUTE')
           OR has_function_privilege('authenticated', p.oid, 'EXECUTE')))),

  (has_function_privilege('authenticated', 'public.delete_account()', 'EXECUTE')
     AND NOT has_function_privilege('anon', 'public.delete_account()', 'EXECUTE')
     AND (SELECT 'search_path=public, pg_temp' = ANY(proconfig)
          FROM pg_proc WHERE oid = 'public.delete_account()'::regprocedure),
   'delete_account: jen pro přihlášené, s pevnou search_path', NULL),

  ((SELECT bool_and(NOT has_table_privilege('anon', t, 'SELECT, INSERT, UPDATE, DELETE'))
    FROM unnest(ARRAY['public.profiles', 'public.routines', 'public.routine_exercises',
                      'public.routine_exercise_sets', 'public.workout_sessions',
                      'public.workout_exercises', 'public.logged_sets',
                      'public.exercise_notes',
                      'public.personal_records']) t),
   'anon nemá práva na žádnou tabulku (Advisor 0026)', NULL),

  ((SELECT bool_and(NOT has_table_privilege('authenticated', t, 'UPDATE'))
    FROM unnest(ARRAY['public.workout_sessions', 'public.workout_exercises',
                      'public.logged_sets', 'public.routine_exercises',
                      'public.routine_exercise_sets']) t)
     AND has_column_privilege('authenticated', 'public.routines', 'name', 'UPDATE')
     AND NOT has_column_privilege('authenticated', 'public.routines', 'user_id', 'UPDATE')
     AND has_column_privilege('authenticated', 'public.profiles', 'username', 'UPDATE')
     AND NOT has_column_privilege('authenticated', 'public.profiles', 'id', 'UPDATE'),
   'klient nemění tréninky a rutiny přímo, jen název rutiny a uživatelské jméno', NULL),

  ((SELECT bool_and(NOT has_table_privilege(r, t, 'TRUNCATE, TRIGGER, REFERENCES'))
    FROM unnest(ARRAY['anon', 'authenticated']) r,
         unnest(ARRAY['public.profiles', 'public.routines', 'public.workout_sessions',
                      'public.logged_sets', 'public.personal_records']) t),
   'klient nemá práva TRUNCATE, TRIGGER ani REFERENCES', NULL),

  (NOT has_function_privilege('anon', 'public.estimated_one_rep_max(numeric,integer)', 'EXECUTE'),
   'anon nesmí volat ani estimated_one_rep_max', NULL),

  ((SELECT count(*) FROM pg_trigger WHERE tgname LIKE '%\_quota' AND NOT tgisinternal) = 6
     AND EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'workout_sessions_inserted_at'),
   'kvóty: 6 triggerů a čas vložení tréninku pro denní limit', NULL),

  ((SELECT with_check LIKE '%routines%' FROM pg_policies
    WHERE tablename = 'workout_sessions' AND cmd = 'INSERT'),
   'trénink smí odkazovat jen na vlastní rutinu', NULL),

  (to_regclass('public.idx_workout_sessions_routine_id') IS NOT NULL,
   'index pro cizí klíč workout_sessions.routine_id', NULL),

  (CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_graphql')
        THEN NULL ELSE true END,
   'rozšíření pg_graphql',
   CASE WHEN EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_graphql')
        THEN 'zapnuté — aplikace GraphQL nepoužívá; Advisor kvůli němu hlásí 0027. Vypnout: Database → Extensions → pg_graphql'
        ELSE 'vypnuté' END),

  ((SELECT count(*) FROM pg_trigger
    WHERE NOT tgisinternal AND tgname IN (
      'logged_sets_prs_insert', 'logged_sets_prs_delete', 'logged_sets_prs_update',
      'workout_sessions_prs_delete', 'workout_exercises_prs_delete',
      'workout_exercises_prs_update', 'routines_updated_at', 'exercise_notes_updated_at',
      'on_auth_user_created')) = 9
     AND NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'after_set_logged'),
   'triggery (rekordy, updated_at, profil) a žádný starý', NULL),

  (NOT EXISTS (
     SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname IN ('public', 'private') AND p.prokind = 'f'
       AND NOT EXISTS (SELECT 1 FROM pg_depend d
                       WHERE d.objid = p.oid AND d.deptype = 'e')
       AND NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) c WHERE c LIKE 'search_path=%')),
   'všechny vlastní funkce mají pevný search_path',
   (SELECT string_agg(p.proname, ', ') FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname IN ('public', 'private') AND p.prokind = 'f'
      AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
      AND NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) c WHERE c LIKE 'search_path=%')))
) AS t(ok, test, detail);

-- ---------------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------------
WITH best AS (
  SELECT DISTINCT ON (ws.user_id, we.exercise_id)
         ws.user_id, we.exercise_id, ls.weight, ls.reps
  FROM logged_sets ls
  JOIN workout_exercises we ON we.id = ls.workout_exercise_id
  JOIN workout_sessions ws ON ws.id = we.session_id
  WHERE ls.reps > 0
  ORDER BY ws.user_id, we.exercise_id,
           estimated_one_rep_max(ls.weight, ls.reps) DESC NULLS LAST,
           ls.reps DESC, ls.logged_at ASC
),
diff AS (
  SELECT 1 FROM best b
  FULL JOIN personal_records pr USING (user_id, exercise_id)
  WHERE pr.id IS NULL OR b.exercise_id IS NULL
     OR pr.weight IS DISTINCT FROM b.weight OR pr.reps IS DISTINCT FROM b.reps
)
INSERT INTO _check (ok, test, detail)
SELECT count(*) = 0, 'osobní rekordy odpovídají uloženým sériím',
       count(*)::text || ' rozdílů'
FROM diff;

INSERT INTO _check (ok, test, detail)
SELECT true, 'počty řádků (informativně)',
       format('profily %s, rutiny %s, cviky %s, plán sérií %s, tréninky %s, cviky v tréninku %s, série %s, rekordy %s, poznámky ke cvikům %s',
         (SELECT count(*) FROM profiles), (SELECT count(*) FROM routines),
         (SELECT count(*) FROM routine_exercises), (SELECT count(*) FROM routine_exercise_sets),
         (SELECT count(*) FROM workout_sessions), (SELECT count(*) FROM workout_exercises),
         (SELECT count(*) FROM logged_sets),
         (SELECT count(*) FROM personal_records), (SELECT count(*) FROM exercise_notes));

-- ---------------------------------------------------------------------------
-- Zkouška ukládání jako přihlášený uživatel (vše se vrátí)
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  v_uid      uuid;
  v_other    text;
  v_text     text;
  v_res      jsonb := '[]'::jsonb;
  v_routine  uuid := gen_random_uuid();
  v_session  uuid := gen_random_uuid();
  v_started  timestamptz := now() - interval '1 hour';
  v_sets     jsonb;
  v_n        int;
  v_row      record;
BEGIN
  SELECT id INTO v_uid FROM profiles ORDER BY created_at LIMIT 1;
  SELECT username INTO v_other FROM profiles WHERE id <> v_uid LIMIT 1;
  IF v_uid IS NULL THEN
    INSERT INTO _check (ok, test, detail)
    VALUES (NULL, 'zkouška RPC přeskočena', 'v databázi není žádný profil');
    RETURN;
  END IF;

  BEGIN
    PERFORM set_config('request.jwt.claim.sub', v_uid::text, true);
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', v_uid, 'role', 'authenticated')::text, true);
    PERFORM set_config('role', 'authenticated', true);

    -- Uložení rutiny: pořadí podle order_index, série do tabulky.
    PERFORM save_routine(
      jsonb_build_object('id', v_routine, 'name', '__kontrola__'),
      '[{"exercise_id":"__a","exercise_name":"A","order_index":1,
         "sets":[{"reps":10,"weight":50},{"reps":8,"weight":55}]},
        {"exercise_id":"__b","exercise_name":"B","order_index":0,"sets":[]}]'::jsonb);

    SELECT count(*) INTO v_n
    FROM routine_exercise_sets s
    JOIN routine_exercises re ON re.id = s.routine_exercise_id
    WHERE re.routine_id = v_routine;
    v_res := v_res || jsonb_build_object('ok', v_n = 2,
      'test', 'save_routine uloží série do routine_exercise_sets', 'detail', 'počet: ' || v_n);

    SELECT exercise_id INTO v_row FROM routine_exercises
    WHERE routine_id = v_routine AND order_index = 0;
    v_res := v_res || jsonb_build_object('ok', v_row.exercise_id = '__b',
      'test', 'save_routine řadí cviky podle order_index', 'detail', NULL);

    -- Opakované uložení nahradí cviky i série.
    PERFORM save_routine(
      jsonb_build_object('id', v_routine, 'name', '__kontrola__'),
      '[{"exercise_id":"__a","exercise_name":"A","order_index":0,"sets":[{"reps":5}]}]'::jsonb);
    SELECT count(*) INTO v_n
    FROM routine_exercise_sets s
    JOIN routine_exercises re ON re.id = s.routine_exercise_id
    WHERE re.routine_id = v_routine;
    v_res := v_res || jsonb_build_object('ok', v_n = 1,
      'test', 'opakované uložení rutiny série nahradí', 'detail', 'počet: ' || v_n);

    -- Nesmyslná hodnota se odmítne.
    BEGIN
      PERFORM save_routine(
        jsonb_build_object('id', v_routine, 'name', '__kontrola__'),
        '[{"exercise_id":"__a","exercise_name":"A","sets":[{"reps":5000}]}]'::jsonb);
      v_res := v_res || jsonb_build_object('ok', false,
        'test', 'save_routine odmítne 5000 opakování', 'detail', 'prošlo');
    EXCEPTION WHEN check_violation THEN
      v_res := v_res || jsonb_build_object('ok', true,
        'test', 'save_routine odmítne 5000 opakování', 'detail', NULL);
    END;

    -- Dokončení tréninku, dvakrát (opakované odeslání). Cvik __a je
    -- v tréninku dvakrát (přidaný znovu), __b bez sérií jen s poznámkou.
    v_sets := jsonb_build_array(
      jsonb_build_object('exercise_id', '__a', 'exercise_name', 'A', 'note', ' rameno ',
        'sets', jsonb_build_array(
          jsonb_build_object('reps', 10, 'weight', 60),
          jsonb_build_object('reps', 8, 'weight', 70))),
      jsonb_build_object('exercise_id', '__b', 'exercise_name', 'B', 'note', 'vynecháno',
        'sets', '[]'::jsonb),
      jsonb_build_object('exercise_id', '__a', 'exercise_name', 'A', 'note', '',
        'sets', jsonb_build_array(jsonb_build_object('reps', 5, 'weight', 40))));
    SELECT * INTO v_row FROM finish_workout(
      jsonb_build_object('id', v_session, 'routine_id', v_routine, 'routine_name', '__kontrola__',
                         'started_at', v_started, 'duration_seconds', 99999),
      v_sets);
    v_res := v_res || jsonb_build_object('ok', v_row.duration_seconds <= 3601,
      'test', 'finish_workout zkrátí délku na dobu tréninku',
      'detail', v_row.duration_seconds || ' s');

    PERFORM finish_workout(
      jsonb_build_object('id', v_session, 'routine_id', v_routine, 'routine_name', '__kontrola__',
                         'started_at', v_started),
      v_sets);
    SELECT count(*) INTO v_n
    FROM logged_sets ls JOIN workout_exercises we ON we.id = ls.workout_exercise_id
    WHERE we.session_id = v_session;
    v_res := v_res || jsonb_build_object('ok', v_n = 3
        AND (SELECT count(*) FROM workout_exercises WHERE session_id = v_session) = 3,
      'test', 'opakované odeslání tréninku cviky ani série nezdvojí', 'detail', 'sérií: ' || v_n);

    SELECT string_agg(format('%s:%s:%s', we.position, we.exercise_id,
                             COALESCE((SELECT string_agg(ls.set_number::text, '' ORDER BY ls.set_number)
                                       FROM logged_sets ls WHERE ls.workout_exercise_id = we.id), '')),
                      ' ' ORDER BY we.position)
    INTO v_text
    FROM workout_exercises we WHERE we.session_id = v_session;
    v_res := v_res || jsonb_build_object(
      'ok', v_text = '0:__a:12 1:__b: 2:__a:1',
      'test', 'finish_workout uloží pořadí cviků a čísla sérií (poznámku ignoruje)', 'detail', v_text);

    -- Poznámka ke cviku: jedna na uživatele a cvik, druhý zápis ji přepíše.
    INSERT INTO exercise_notes (user_id, exercise_id, note) VALUES (v_uid, '__a', 'první');
    INSERT INTO exercise_notes (user_id, exercise_id, note) VALUES (v_uid, '__a', 'lavice 3')
      ON CONFLICT (user_id, exercise_id) DO UPDATE SET note = EXCLUDED.note;
    SELECT note INTO v_text FROM exercise_notes WHERE user_id = v_uid AND exercise_id = '__a';
    v_res := v_res || jsonb_build_object('ok', v_text = 'lavice 3',
      'test', 'poznámka ke cviku se uloží a přepíše (exercise_notes)', 'detail', v_text);
    BEGIN
      INSERT INTO exercise_notes (user_id, exercise_id, note) VALUES (gen_random_uuid(), '__a', 'cizí');
      v_res := v_res || jsonb_build_object('ok', false,
        'test', 'RLS: poznámku za jiného uživatele uložit nejde', 'detail', 'prošlo');
    EXCEPTION WHEN insufficient_privilege OR foreign_key_violation THEN
      v_res := v_res || jsonb_build_object('ok', true,
        'test', 'RLS: poznámku za jiného uživatele uložit nejde', 'detail', SQLSTATE);
    END;

    SELECT weight, reps INTO v_row FROM personal_records
    WHERE user_id = v_uid AND exercise_id = '__a';
    v_res := v_res || jsonb_build_object('ok', v_row.weight = 70 AND v_row.reps = 8,
      'test', 'trigger spočítá rekord (70 kg × 8 > 60 kg × 10)',
      'detail', v_row.weight || ' kg × ' || v_row.reps);

    -- Smazání cviku z tréninku (série kaskádou) rekord přepočítá.
    DELETE FROM workout_exercises WHERE session_id = v_session AND position = 0;
    SELECT weight, reps INTO v_row FROM personal_records
    WHERE user_id = v_uid AND exercise_id = '__a';
    v_res := v_res || jsonb_build_object('ok', v_row.weight = 40,
      'test', 'smazání cviku z tréninku přepočítá rekord',
      'detail', v_row.weight || ' kg × ' || v_row.reps);

    SELECT * INTO v_row FROM get_profile_stats();
    v_res := v_res || jsonb_build_object('ok', v_row.total_workouts >= 1,
      'test', 'get_profile_stats vrací statistiky', 'detail', 'tréninků: ' || v_row.total_workouts);

    -- Jméno jiného uživatele (jinou velikostí písmen) odmítne unikátní index.
    IF v_other IS NULL THEN
      v_res := v_res || jsonb_build_object('ok', NULL,
        'test', 'obsazené jméno odmítne databáze', 'detail', 'přeskočeno — jen jeden profil');
    ELSE
      BEGIN
        UPDATE profiles SET username = upper(v_other) WHERE id = v_uid;
        v_res := v_res || jsonb_build_object('ok', false,
          'test', 'obsazené jméno odmítne databáze', 'detail', 'prošlo');
      EXCEPTION WHEN unique_violation THEN
        v_res := v_res || jsonb_build_object('ok', SQLERRM LIKE '%username%',
          'test', 'obsazené jméno odmítne databáze (bez ohledu na velikost písmen)',
          'detail', NULL);
      END;
    END IF;

    -- Jiný uživatel nic z toho nevidí.
    PERFORM set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);
    PERFORM set_config('request.jwt.claims',
      json_build_object('sub', current_setting('request.jwt.claim.sub'),
                        'role', 'authenticated')::text, true);
    SELECT (SELECT count(*) FROM routines WHERE id = v_routine)
         + (SELECT count(*) FROM routine_exercise_sets)
         + (SELECT count(*) FROM workout_exercises WHERE session_id = v_session)
         + (SELECT count(*) FROM logged_sets)
         + (SELECT count(*) FROM exercise_notes)
    INTO v_n;
    v_res := v_res || jsonb_build_object('ok', v_n = 0,
      'test', 'RLS: cizí uživatel nevidí rutinu, cviky, série, trénink ani poznámky', 'detail', 'viditelných řádků: ' || v_n);

    RAISE EXCEPTION '__rollback__';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> '__rollback__' THEN
      v_res := v_res || jsonb_build_object('ok', false,
        'test', 'zkouška RPC spadla', 'detail', SQLSTATE || ': ' || SQLERRM);
    END IF;
  END;

  INSERT INTO _check (ok, test, detail)
  SELECT (r->>'ok')::boolean, r->>'test', r->>'detail'
  FROM jsonb_array_elements(v_res) r;
END;
$$;

SELECT ok, test, detail FROM _check ORDER BY n;
