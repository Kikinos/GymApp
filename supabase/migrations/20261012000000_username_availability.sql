-- Kontrola dostupnosti uživatelského jména.
--
-- Klient tuto funkci volá při onboardingu (supabase_auth_datasource.dart),
-- ale v migracích chyběla. Bez ní se registrovaný uživatel nedostane přes
-- obrazovku volby jména — volání skončí chybou PGRST202 a router ho pořád
-- vrací zpět na /onboarding.
--
-- SECURITY DEFINER je nutné: politika na profiles dovoluje číst jen vlastní
-- řádek, takže běžným SELECTem unikátnost ověřit nelze. Funkce vrací pouze
-- ANO/NE, nikdy data cizího profilu. SET search_path brání podvržení
-- schématu při volání.
CREATE OR REPLACE FUNCTION public.is_username_available(
  check_username text,
  for_user_id    uuid
)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE lower(username) = lower(check_username)
      AND id <> for_user_id
  );
$$;

REVOKE ALL ON FUNCTION public.is_username_available(text, uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.is_username_available(text, uuid) TO authenticated;

-- Profil zakládá trigger handle_new_user, ale klient má v updateUsername
-- záložní vkládání, které bez této politiky RLS vždy odmítne.
DROP POLICY IF EXISTS "Users insert own profile" ON profiles;
CREATE POLICY "Users insert own profile" ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- PostgREST si drží schéma v paměti; po přidání funkce ho musí načíst znovu,
-- jinak hlásí "Could not find the function public.is_username_available".
NOTIFY pgrst, 'reload schema';
