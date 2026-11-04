-- Zpevnění API podle Supabase Security Advisoru (2026-11-03).
--
--  1. Interní funkce (přepočet rekordů a všechny triggerové funkce) jsou
--     ve schématu private, které PostgREST nevystavuje. Ve schématu public
--     zůstávají jen funkce, které aplikace volá (finish_workout,
--     save_routine, get_profile_stats) a čistý výpočet estimated_one_rep_max.
--     Advisor (lint 0028/0029) hlásil SECURITY DEFINER funkce spustitelné
--     přes /rest/v1/rpc pro anon i přihlášené.
--  2. is_username_available je zrušená. Unikátnost jména hlídá unikátní
--     index profiles_username_lower_key; klient při obsazeném jménu dostane
--     chybu 23505 a zobrazí „Toto jméno je již obsazeno“. Odpadá tím
--     SECURITY DEFINER funkce obcházející RLS i souběh mezi kontrolou
--     a uložením.
--  3. Role anon nemá žádná práva na tabulky — aplikace bez přihlášení
--     tabulky nečte (lint 0026). Pozor: Supabase nové tabulky ve schématu
--     public automaticky zpřístupní i anon, nová tabulka potřebuje REVOKE.
--  4. Index pro cizí klíč workout_sessions.routine_id (lint 0001).
--
-- Spustit jde opakovaně. Triggery odkazují na funkce přes OID, přesun
-- do jiného schématu je nerozbije; právo EXECUTE na triggerovou funkci
-- se kontroluje jen při vytváření triggeru, ne při jeho spuštění.

-- ===========================================================================
-- 1. Schéma private
-- ===========================================================================
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM public, anon, authenticated;
COMMENT ON SCHEMA private IS
  'Interní funkce databáze (triggery, přepočty). PostgREST schéma nevystavuje, klient k němu nemá přístup.';

DO $$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY[
    'refresh_personal_records(uuid,text[])',
    'logged_sets_refresh_prs_insert()',
    'logged_sets_refresh_prs_delete()',
    'logged_sets_refresh_prs_update()',
    'workout_sessions_refresh_prs_delete()',
    'handle_new_user()',
    'update_updated_at()'
  ]
  LOOP
    IF to_regprocedure('public.' || f) IS NOT NULL THEN
      IF to_regprocedure('private.' || f) IS NULL THEN
        EXECUTE format('ALTER FUNCTION public.%s SET SCHEMA private', f);
      ELSIF NOT EXISTS (SELECT 1 FROM pg_trigger
                        WHERE tgfoid = to_regprocedure('public.' || f)) THEN
        -- Kopie v public vznikla opakovaným spuštěním starší migrace
        -- (20261103000000 obsahuje CREATE OR REPLACE refresh_personal_records).
        EXECUTE format('DROP FUNCTION public.%s', f);
      ELSE
        RAISE NOTICE 'public.% left in place: a trigger still uses it', f;
      END IF;
    END IF;

    EXECUTE format('REVOKE ALL ON FUNCTION private.%s FROM public, anon, authenticated', f);
  END LOOP;
END;
$$;

-- Triggery přepočtu volají refresh_personal_records bez schématu.
ALTER FUNCTION private.logged_sets_refresh_prs_insert()      SET search_path = public, private;
ALTER FUNCTION private.logged_sets_refresh_prs_delete()      SET search_path = public, private;
ALTER FUNCTION private.logged_sets_refresh_prs_update()      SET search_path = public, private;
ALTER FUNCTION private.workout_sessions_refresh_prs_delete() SET search_path = public, private;

COMMENT ON FUNCTION private.refresh_personal_records(uuid, text[]) IS
  'Přepočítá osobní rekordy uživatele z logged_sets (p_exercises NULL = všechny cviky). Volají ji jen triggery.';
COMMENT ON FUNCTION private.logged_sets_refresh_prs_insert() IS
  'Trigger: po vložení sérií přepočítá rekordy dotčených cviků.';
COMMENT ON FUNCTION private.logged_sets_refresh_prs_delete() IS
  'Trigger: po smazání sérií přepočítá rekordy dotčených cviků.';
COMMENT ON FUNCTION private.logged_sets_refresh_prs_update() IS
  'Trigger: po úpravě sérií přepočítá rekordy dotčených cviků.';
COMMENT ON FUNCTION private.workout_sessions_refresh_prs_delete() IS
  'Trigger: po smazání tréninku přepočítá všechny rekordy uživatele.';
COMMENT ON FUNCTION private.handle_new_user() IS
  'Trigger na auth.users: založí profil s dočasným jménem user_<8 znaků ID>.';
COMMENT ON FUNCTION private.update_updated_at() IS
  'Trigger: nastaví updated_at na čas úpravy.';

-- ===========================================================================
-- 2. Kontrola jména přes unikátní index místo funkce
-- ===========================================================================
DROP FUNCTION IF EXISTS public.is_username_available(text);
DROP FUNCTION IF EXISTS public.is_username_available(text, uuid);

-- ===========================================================================
-- 3. Tabulky jen pro přihlášené
-- ===========================================================================
REVOKE ALL ON
  public.profiles,
  public.routines,
  public.routine_exercises,
  public.routine_exercise_sets,
  public.workout_sessions,
  public.logged_sets,
  public.personal_records
FROM anon;

-- ===========================================================================
-- 4. Index pro cizí klíč
-- ===========================================================================
-- Smazání rutiny nastaví routine_id = NULL u jejích tréninků (ON DELETE
-- SET NULL); bez indexu by se procházely všechny tréninky.
CREATE INDEX IF NOT EXISTS idx_workout_sessions_routine_id
  ON public.workout_sessions (routine_id);

NOTIFY pgrst, 'reload schema';
