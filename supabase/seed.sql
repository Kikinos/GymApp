-- Testovací data JEN pro lokální Supabase v Dockeru (`npx supabase start` / `db reset`).
-- Do cloudového projektu se seed nikdy neposílá.
--
-- Testovací účet:  e-mail  tester@progress.local
--                  heslo   Tester123!
-- Uživatelské jméno je už nastavené, takže se přeskočí onboarding.

DO $$
DECLARE
  uid uuid := '11111111-1111-4111-8111-111111111111';
BEGIN
  INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    -- GoTrue neumí NULL v textových tokenech, musí to být prázdné řetězce.
    confirmation_token, recovery_token, email_change_token_new, email_change
  ) VALUES (
    '00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated',
    'tester@progress.local', extensions.crypt('Tester123!', extensions.gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}', '{}', now(), now(),
    '', '', '', ''
  );

  INSERT INTO auth.identities (
    id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at
  ) VALUES (
    gen_random_uuid(), uid, uid::text, 'email',
    jsonb_build_object('sub', uid::text, 'email', 'tester@progress.local', 'email_verified', true),
    now(), now(), now()
  );

  -- Profil založil trigger s dočasným jménem user_xxxxxxxx.
  UPDATE public.profiles SET username = 'tester' WHERE id = uid;
END;
$$;
