# PRogress

Fitness aplikace pro plánování tréninků, zaznamenávání sérií v reálném čase, sledování historie a osobních rekordů. Ročníkový projekt ve **Flutteru** s **Clean Architecture**, **Riverpod**, **Supabase** a **ExerciseDB API**.

Dokumentace ročníkového projektu (PDF): [dokumentace/PRogress_dokumentace.pdf](dokumentace/PRogress_dokumentace.pdf)

---

## Obsah

- [Funkce](#funkce)
- [Technologie](#technologie)
- [Požadavky](#požadavky)
- [Instalace a spuštění](#instalace-a-spuštění)
- [Konfigurace Supabase](#konfigurace-supabase)
- [Architektura](#architektura)
- [Obrazovky aplikace](#obrazovky-aplikace)
- [ExerciseDB API](#exercisedb-api)
- [Testování](#testování)
- [Řešení problémů](#řešení-problémů)
- [Licence a atribuce](#licence-a-atribuce)

---

## Funkce

### Autentizace a profil
- Registrace a přihlášení e-mailem a heslem (Supabase Auth)
- Onboarding — výběr uživatelského jména po prvním přihlášení
- Uživatel zůstává přihlášený, dokud se sám neodhlásí
- Profil se statistikami (tréninky, čas, celkový objem, rekordy) a nastavením (vzhled podle systému / světlý / tmavý, kg/lbs, výchozí pauza, týdenní cíl)
- Lokální notifikace: konec pauzy (naplánovaná v systému, přijde i s aplikací na pozadí) a volitelná denní připomínka v nastaveném čase; o povolení se aplikace ptá až ve chvíli, kdy je potřeba
- Při odhlášení se ze zařízení smažou lokální kopie rutin i rozpracovaný trénink
- Smazání účtu i se všemi daty přímo z profilu (RPC `delete_account`)

### Rutiny
- Vytváření, úprava a mazání rutin
- Přidávání cviků z katalogu ExerciseDB (celá obrazovka s filtry)
- Plán sérií po cviku — váha a opakování na každý řádek, přidávání/odebírání sérií
- Smazání rutiny přejetím s možností **Zpět** (na serveru se smaže až po vypršení nabídky)
- Offline-first ukládání a synchronizace s Supabase (Isar cache)

### Aktivní trénink
- Spuštění z rutiny nebo obnovení nedokončeného draftu
- Zapisování sérií (váha, opakování), odpočítávač pauzy (počítá od času konce, takže běží správně i na pozadí; ±15 s)
- Úpravy během tréninku: přidat / nahradit / odebrat cvik, změnit pořadí, odebrat sérii přejetím doleva (jednorázová nápověda), poznámka ke cviku
- Detekce osobních rekordů (PR banner) podle odhadu 1RM
- Shrnutí s volbou uložit změny i do rutiny, nebo trénink zahodit; délku tréninku jde ve shrnutí ručně opravit (zapomenuté stopky)
- Autosave konceptu (i na webu, do localStorage) a obnovení po pádu nebo zavření aplikace

### Domů, historie, katalog
- Dashboard — poslední trénink, týdenní cíl a přehled, osobní rekordy
- Historie tréninků v měsíčním kalendáři s odznakem **PR** u tréninků, ve kterých padl rekord; detail s délkou, počtem sérií, objemem a zvýrazněnou rekordní sérií
- Detail cviku: návod, poznámka, historie sérií a **graf progrese** (odhad 1RM, nejtěžší série, objem; u cviků s vlastní vahou opakování)
- Katalog ~1 500 cviků — abecední řazení, filtr svalových skupin, stránkování, cache, timeouty sítě

---

## Technologie

| Oblast | Nástroj |
|--------|---------|
| Framework | [Flutter](https://flutter.dev) 3.41 (Dart 3.11) |
| Stav | [Riverpod](https://riverpod.dev) |
| Navigace | [GoRouter](https://pub.dev/packages/go_router) |
| Backend | [Supabase](https://supabase.com) — Auth, Postgres, RLS |
| Lokální DB | [Isar](https://isar.dev) — cache cviků, rutin, draft tréninku |
| Knihovna cviků | [ExerciseDB V1](https://oss.exercisedb.dev/docs) |
| HTTP | Dio, cached_network_image |
| Notifikace | flutter_local_notifications |

**Architektura:** `domain` (entity, use cases) → `data` (datasources, repos) → `presentation` (screens, providers)

**Platformy:** Windows, Linux, Web, Android, iOS

---

## Požadavky

- **Flutter SDK** 3.41 nebo novější (`flutter --version`)
- **Supabase projekt** (viz [Konfigurace Supabase](#konfigurace-supabase))
- Soubor `.env` s URL a anon klíčem, nebo stejné hodnoty předané přes `--dart-define`

Další nástroje podle cílové platformy:

| Platforma | Co je potřeba |
|-----------|----------------|
| Windows | Visual Studio Build Tools — workload *Desktop development with C++*, režim vývojáře |
| Linux | `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev` |
| Web | Chrome nebo Chromium |
| Android / iOS | Android Studio nebo Xcode (`flutter doctor`) |

Na webu není persistentní Isar cache — data rutin a historie jdou přes Supabase. Rozpracovaný trénink se na webu ukládá do `localStorage`.

---

## Instalace a spuštění

```bash
cd GymApp
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

`build_runner` vygeneruje Isar schémata v `lib/data/datasources/local/`.

Zkopíruj `.env.example` jako `.env` a vyplň hodnoty:

```env
SUPABASE_URL=https://xxxx.supabase.co
SUPABASE_ANON_KEY=eyJ...
EXERCISEDB_API_KEY=
```

`EXERCISEDB_API_KEY` je volitelný — bezplatné API na `oss.exercisedb.dev` funguje i bez klíče.

Místo `.env` jde hodnoty předat při spuštění nebo buildu (mají přednost před `.env`):

```bash
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
```

> Hodnoty z `.env` i z `--dart-define` jsou v hotové aplikaci čitelné (na webu přímo v souborech stránky). Patří sem proto jen **veřejný** anon / publishable klíč — přístup k datům chrání Row Level Security v databázi. Klíč `service_role` do aplikace nikdy nedávej.

Když konfigurace chybí, aplikace nespadne, ale ukáže obrazovku „Chybí konfigurace“ s návodem.

Spuštění:

```bash
flutter devices
flutter run -d windows   # nebo linux, chrome, android, ios
```

| Příkaz | Popis |
|--------|-------|
| `r` | Hot reload |
| `R` | Hot restart |
| `flutter test` | Unit a widget testy |
| `flutter analyze` | Statická analýza |

### Build pro Android (APK)

```bash
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk
```

Bez podpisového klíče se release podepíše debug klíčem (Gradle na to při buildu upozorní) — APK jde nainstalovat, ale ne nahrát do Google Play. Vlastní klíč:

1. `keytool -genkey -v -keystore ~/progress-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias progress`
2. Vytvoř `android/key.properties` (je v `.gitignore`, nikdy ho necommituj):
   ```properties
   storePassword=…
   keyPassword=…
   keyAlias=progress
   storeFile=C:/Users/ja/progress-release.jks
   ```
3. `flutter build apk --release` nebo `flutter build appbundle`.

Release build má vypnutou zálohu aplikačních dat (`allowBackup=false` + `data_extraction_rules.xml`), aby se přihlašovací token nedostal do záloh ani na jiné zařízení.

### Ikona aplikace

Zdrojové obrázky jsou v `assets/icon/`, kreslí je skript `tool/icon/generate_icon_test.dart`. Přegenerování:

```bash
flutter test tool/icon/generate_icon_test.dart
dart run flutter_launcher_icons
```

Pozor: `flutter_launcher_icons` 0.14.4 přepíše v `ios/Runner.xcodeproj/project.pbxproj` hodnotu `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` na `AppIcon` — vrať ji na `YES`.

### Spuštění v Dockeru (webová verze)

Stačí mít Docker a vyplněný `.env` (Flutter není potřeba, build proběhne v kontejneru):

```bash
cd GymApp
docker compose up -d --build
```

Aplikace pak běží na <http://localhost:8080>. Zastavení: `docker compose down`. Port je navázaný jen na `127.0.0.1`, z jiných zařízení v síti dostupný není.

- `Dockerfile` má dvě fáze: obraz `ghcr.io/cirruslabs/flutter` vygeneruje Isar schémata a spustí `flutter build web`, výsledek pak obsluhuje webový server `nginx`.
- Klíče nejsou součástí image. Soubor `assets/.env` zapíše kontejner při startu z proměnných prostředí (`docker/40-write-env.sh`). Bez `SUPABASE_URL` a `SUPABASE_ANON_KEY` kontejner skončí s chybou.
- Bez compose: `docker build -t progress-web .` a `docker run -p 8080:80 --env-file .env progress-web`.
- Služba `web` používá Supabase v cloudu. Pro databázi v Dockeru slouží `web-local`, viz další oddíl.

### Lokální Supabase v Dockeru

Celý backend (Postgres, Auth, REST API, Studio) jde spustit lokálně přes Supabase CLI. Hodí se pro vývoj, zkoušení migrací a prezentaci bez internetu.

> **Lokální databáze je úplně oddělená od cloudu.** Tvůj účet, rutiny ani tréninky z cloudu v ní nejsou. Přihlas se testovacím účtem ze seedu (údaje jsou v komentáři v `supabase/seed.sql`) nebo si v aplikaci zaregistruj nový účet. Lokálně se e-mail nepotvrzuje.

```bash
cd GymApp
npm install            # jen poprvé: nainstaluje Supabase CLI (package.json)
npm run local:up       # spustí Supabase + aplikaci; poprvé stahuje image (několik GB)
npm run local:down     # zastaví obojí, data v lokální DB zůstanou
```

`local:up` vždy znovu zbuildí image z aktuálního kódu, takže v něm jsou i nejnovější změny. Cloudová verze (`docker compose up -d --build web`, port 8080) se tím nijak nemění.

| Co | Kde |
|----|-----|
| Aplikace (proti lokální DB) | <http://localhost:8081> |
| Supabase Studio (tabulky, SQL editor, uživatelé) | <http://127.0.0.1:54323> |
| Zachycené e-maily (registrace, reset hesla) | <http://127.0.0.1:54324> |
| Postgres | `postgresql://postgres:postgres@127.0.0.1:54322/postgres` |

- Při prvním startu se na prázdnou databázi postupně aplikují všechny migrace ze `supabase/migrations` a pak `supabase/seed.sql`.
- `npm run local:reset` smaže lokální data a znovu pustí migrace i seed. Kontrola schématu: `docker exec -i supabase_db_progress psql -U postgres < supabase/verify_schema.sql`.
- `.env.local` obsahuje adresu a klíč lokální instance. Když chybí, vypiš je přes `npm run local:status` (`API_URL` a `PUBLISHABLE_KEY`). Jsou to výchozí lokální klíče, ne cloudové.
- Pozor: `docker compose --profile local down` smaže kontejnery **obou** verzí (8080 i 8081). Nic se tím neztratí, data jsou v Supabase, ale obě se pak musí znovu spustit.
- Konfigurace je v `supabase/config.jsonc`. Realtime, Storage, Edge Functions a logování jsou vypnuté, aplikace je nepoužívá.
- Supabase CLI publikuje porty kontejnerů (54321–54324) přes Docker na všech rozhraních. Na sdílené síti je zakaž ve firewallu, nebo v Docker Desktopu nastav výchozí adresu publikování (`"ip": "127.0.0.1"` v *Settings → Docker Engine*). Lokální stack používá veřejně známá výchozí hesla a klíče.

---

## Konfigurace Supabase

1. Vytvoř projekt na [supabase.com](https://supabase.com).
2. V **SQL Editor** spusť všechny migrace ze složky [`supabase/migrations/`](supabase/migrations/) v pořadí podle názvu (časového razítka):
   1. `20250617000000_initial_schema.sql` — tabulky, RLS, trigger profilu
   2. `20250617120000_routine_exercise_sets.sql` — plán sérií (později převeden do tabulky)
   3. `20261012000000_username_availability.sql` — kontrola dostupnosti jména
   4. `20261021000000_atomic_saves.sql` — RPC `finish_workout` a `save_routine`
   5. `20261021010000_data_constraints.sql` — kontroly hodnot (CHECK)
   6. `20261021020000_schema_review.sql` — rekordy podle 1RM, indexy, RLS
   7. `20261103000000_data_model_review.sql` — normalizace plánu sérií, unikátní pořadí, datový slovník
   8. `20261103010000_api_hardening.sql` — interní funkce ve schématu `private`, tabulky jen pro přihlášené (podle Supabase Security Advisoru)
   9. `20261117000000_workout_exercises.sql` — cviky v tréninku jako vlastní tabulka (pořadí), převod uložených sérií
   10. `20261118000000_exercise_notes.sql` — poznámka ke cviku jedna na uživatele a cvik (místo poznámky v každém tréninku)
   11. `20261229000000_security_hardening.sql` — kvóty proti zahlcení databáze (tréninky a rutiny na účet, cviky a série v tréninku), dočasné jméno nové registrace bez kolizí, `pg_temp` na konci `search_path`
   12. `20261230000000_security_review.sql` — zápis jen přes RPC (odebrané `UPDATE` na tabulky tréninku, u rutiny a profilu jen název a jméno), denní limit 20 uložených tréninků, trénink jen k vlastní rutině, RPC `delete_account` pro smazání účtu

   Stav databáze pak ověří [`supabase/verify_schema.sql`](supabase/verify_schema.sql): vlož ho do SQL Editoru a spusť — vrátí tabulku kontrol (struktura, práva, RLS, konzistence rekordů a zkušební uložení rutiny i tréninku, které se na konci vrátí). Nic v databázi nezmění.
3. V **Authentication → Providers** zapni **Email** a nech zapnuté **Confirm email**.
   V **Authentication → Policies / Passwords** nastav minimální délku hesla 8 znaků a požadavek na malé i velké písmeno, číslici a symbol (aplikace to kontroluje jen v klientu, platit to musí i na serveru) a ideálně zapni kontrolu uniklých hesel. Proti hromadným registracím pomůže CAPTCHA v **Authentication → Attack Protection**.
4. Z **Project Settings → API** zkopíruj **Project URL** a **anon public** klíč do `.env`.

### Datový model

```mermaid
erDiagram
    auth_users ||--|| profiles : "1:1"
    profiles ||--o{ routines : vlastní
    profiles ||--o{ workout_sessions : vlastní
    profiles ||--o{ personal_records : vlastní
    profiles ||--o{ exercise_notes : "poznámky ke cvikům"
    routines ||--o{ routine_exercises : obsahuje
    routine_exercises ||--o{ routine_exercise_sets : "plán sérií"
    routines |o--o{ workout_sessions : "vznikl z (SET NULL)"
    workout_sessions ||--o{ workout_exercises : obsahuje
    workout_exercises ||--o{ logged_sets : "odcvičené série"
    workout_sessions |o--o{ personal_records : "rekord padl v (SET NULL)"

    profiles {
        uuid id PK "= auth.users.id"
        text username UK "3–20 znaků, unikátní bez ohledu na velikost"
        timestamptz created_at
    }
    routines {
        uuid id PK
        uuid user_id FK
        text name "1–100 znaků"
        timestamptz created_at
        timestamptz updated_at "trigger"
    }
    routine_exercises {
        uuid id PK
        uuid routine_id FK
        text exercise_id "ID v ExerciseDB"
        text exercise_name "snímek"
        text exercise_gif_url "snímek"
        int order_index "UNIQUE s routine_id"
    }
    routine_exercise_sets {
        uuid id PK
        uuid routine_exercise_id FK
        int set_index "UNIQUE s routine_exercise_id"
        int reps "0–999"
        numeric weight "kg, 0–1000"
    }
    workout_sessions {
        uuid id PK
        uuid user_id FK
        uuid routine_id FK "nullable"
        text routine_name "snímek"
        timestamptz started_at
        timestamptz finished_at ">= started_at"
        int duration_seconds "<= finished_at - started_at"
        text notes "max 2000 znaků"
    }
    workout_exercises {
        uuid id PK
        uuid session_id FK
        int position "UNIQUE se session_id"
        text exercise_id "ID v ExerciseDB"
        text exercise_name "snímek"
    }
    logged_sets {
        uuid id PK
        uuid workout_exercise_id FK
        int set_number "UNIQUE s workout_exercise_id"
        int reps "0–999"
        numeric weight "kg, 0–1000"
        timestamptz logged_at "čas odškrtnutí"
    }
    personal_records {
        uuid id PK
        uuid user_id FK "UNIQUE s exercise_id"
        text exercise_id
        text exercise_name
        numeric weight "rekordní série"
        int reps "rekordní série"
        numeric estimated_1rm "Epley"
        uuid session_id FK "nullable"
        timestamptz achieved_at
    }
    exercise_notes {
        uuid user_id PK, FK "PK s exercise_id"
        text exercise_id PK "ID v ExerciseDB"
        text note "1–1000 znaků"
        timestamptz updated_at "trigger"
    }
```

| Tabulka | Účel |
|---------|------|
| `profiles` | Uživatelské jméno, 1:1 k účtu (zakládá trigger po registraci) |
| `routines` | Šablona tréninku (rutina) |
| `routine_exercises` | Cvik v rutině a jeho pořadí |
| `routine_exercise_sets` | Plánovaná série cviku (opakování, váha) |
| `workout_sessions` | Dokončený trénink — vzniká až při dokončení (RPC `finish_workout`) |
| `workout_exercises` | Cvik v tréninku — pořadí, jak se cvičil |
| `logged_sets` | Odcvičená série cviku |
| `exercise_notes` | Poznámka uživatele ke cviku (nastavení stroje…) — jedna na cvik, ukáže se v každém tréninku |
| `personal_records` | Osobní rekord cviku — odvozená tabulka, počítá ji databáze |

**Rozhodnutí v návrhu**

- **Katalog cviků není v databázi.** Cviky pocházejí z externího API ExerciseDB, `exercise_id` je jejich ID bez cizího klíče. Název (a u rutiny obrázek) se proto ukládá jako **snímek v době uložení** — historie má ukazovat, co uživatel cvičil, i když se katalog změní. Stejně `workout_sessions.routine_name` zůstává i po přejmenování nebo smazání rutiny.
- **`personal_records` je odvozená tabulka** (materializovaný agregát nad `logged_sets`). Zapisuje ji výhradně funkce `refresh_personal_records` volaná triggery, klient ji jen čte. Rekord = série s nejvyšším odhadem 1RM (Epley); u cviků bez váhy nejvíc opakování.
- **`duration_seconds`** je čistý čas podle stopek aplikace, a proto může být kratší než `finished_at − started_at`, nikdy delší (CHECK).
- **Atomické ukládání**: trénink i rutina se ukládají jedním voláním RPC v jedné transakci — buď celé, nebo vůbec. Opakované odeslání tréninku série nezdvojí.
- **Unikátnost jména hlídá jen databáze** (unikátní index bez ohledu na velikost písmen). Aplikace se předem neptá, zda je jméno volné — rovnou ho uloží a obsazené jméno pozná z chyby. Kontrola a uložení jsou tak jeden krok bez souběhu.
- **API = schéma `public`, vnitřnosti = schéma `private`.** V `public` jsou jen tabulky a funkce, které aplikace volá (`finish_workout`, `save_routine`, `get_profile_stats`, `delete_account`), a pomocná `estimated_one_rep_max` (jen pro přihlášené). Triggery a přepočet rekordů jsou v `private`, které PostgREST nevystavuje. Nepřihlášený uživatel (`anon`) nemá práva na žádnou tabulku ani funkci aplikace.
- **Trénink je souměrný s rutinou**: `workout_sessions → workout_exercises → logged_sets` jako `routines → routine_exercises → routine_exercise_sets`. Cvik (název, pořadí) je uložený jednou, ne u každé série. Během tréninku jde cviky přeřadit, nahradit a odebrat — uloží se pořadí, ve kterém se skutečně cvičily; rutina se změní jen tehdy, když to uživatel při dokončení potvrdí.
- **Poznámka ke cviku není součást historie.** Je to „návod pro příště“ (`exercise_notes`, klíč uživatel + cvik): v tréninku se píše rovnou do pole pod cvikem a ukáže se při každém dalším tréninku i v detailu cviku.
- **Váhy jsou vždy v kg**; přepočet na lbs dělá jen zobrazení.
- Podrobný popis sloupců je přímo ve schématu (`COMMENT ON`), v Supabase je vidět v Table Editoru.

Na všech tabulkách je zapnuté **RLS** — uživatel vidí a mění jen vlastní data. Tabulky bez `user_id` (`routine_exercises`, `routine_exercise_sets`, `workout_exercises`, `logged_sets`) ověřují vlastnictví přes nadřazenou rutinu nebo trénink.

---

## Architektura

```
GymApp/
├── lib/
│   ├── app/                    # GymLogApp (MaterialApp.router)
│   ├── core/
│   │   ├── config/             # AppConfig (.env / --dart-define)
│   │   ├── constants/          # barvy, řetězce
│   │   ├── theme/
│   │   ├── services/           # notifikace
│   │   └── utils/
│   ├── domain/
│   │   ├── entities/
│   │   ├── repositories/       # abstraktní rozhraní
│   │   └── usecases/
│   ├── data/
│   │   ├── datasources/
│   │   │   ├── local/          # Isar
│   │   │   ├── remote/         # ExerciseDB
│   │   │   └── supabase/
│   │   ├── models/
│   │   └── repositories/       # implementace
│   └── presentation/
│       ├── providers/          # Riverpod
│       ├── router/             # GoRouter, auth redirect
│       ├── screens/
│       └── widgets/
├── dokumentace/                # PDF dokumentace ročníkového projektu
├── supabase/migrations/
├── test/
└── .env                        # není v gitu — zkopíruj z .env.example
```

---

## Obrazovky aplikace

```
┌──────────────────────────────────────────────┐
│  Domů  │  Rutiny  │  [Start]  │  Historie  │  Profil  │
└──────────────────────────────────────────────┘
```

| Sekce | Co obsahuje |
|-------|-------------|
| **Domů** | Pozdrav, týdenní statistiky, poslední trénink, PR |
| **Rutiny** | Seznam rutin, detail, editor, spuštění tréninku |
| **Start** | Rychlé spuštění tréninku ze středu spodní lišty |
| **Historie** | Kalendář dokončených tréninků, detail se sériemi a rekordy |
| **Profil** | Statistiky, nastavení, odhlášení, smazání účtu |
| **Cviky** | Katalog ExerciseDB (dostupný z menu / pickeru) |

Auth flow: `/loading` → přihlášení nebo `/home` → případně `/onboarding`.

---

## ExerciseDB API

```
https://oss.exercisedb.dev/api/v1/exercises
```

- ~1 500 cviků, metadata (svaly, vybavení, instrukce), GIF média
- Filtr `targetMuscles`, stránkování `after` + `limit` (max 25)
- Lokální cache v Isar (TTL 24 h), throttling požadavků
- V katalogu a rutinách animované GIFy; při běžícím tréninku statický náhled (první snímek)

Implementace: `lib/data/datasources/remote/exercise_db_datasource.dart`

> API běží na **`oss.exercisedb.dev`**, ne na doméně `exercisedb.dev`.

---

## Testování

```bash
flutter test
```

Pokrývá mimo jiné detekci osobních rekordů, start a úpravy běžícího tréninku, časovač pauzy, převod historie na body grafu progrese, stránkování, souběh odpovědí při vyhledávání, převod nastavení ze starší verze, formátování (váha, objem, čas, skloňování) a widgety rutin, sérií a grafu.

Na GitHubu totéž (v časovém pásmu Europe/Prague) spouští workflow [`.github/workflows/ci.yml`](.github/workflows/ci.yml): formátování, `flutter analyze`, `flutter test` a build webu při každém pushi a pull requestu.

---

## Řešení problémů

| Problém | Řešení |
|---------|--------|
| `flutter` není příkaz | Přidej Flutter do PATH a restartuj terminál |
| Symlinky na Windows | Zapni režim vývojáře |
| Chybí C++ toolchain | Visual Studio Build Tools — Desktop development with C++ |
| Přihlášení nefunguje | Zkontroluj `.env`, migrace a Email provider v Supabase |
| Rutiny bez cviků po uložení | Spusť všechny SQL migrace v pořadí (viz [Konfigurace Supabase](#konfigurace-supabase)) |
| Nechodí notifikace konce pauzy | Povol notifikace aplikaci v nastavení systému; na Androidu 12+ případně i „Budíky a připomenutí“ pro přesný čas. Na webu a Windows notifikace nejsou. |
| Cviky se nenačítají | Ověř připojení; endpoint `https://oss.exercisedb.dev/api/v1/exercises?limit=1` |
| Linux: chybí GTK | `sudo apt-get install libgtk-3-dev clang cmake ninja-build pkg-config` |
| Platforma není v `flutter devices` | `flutter config --enable-web` / `--enable-linux-desktop` |

---

## Licence a atribuce

- **Ročníkový projekt**
- **ExerciseDB V1** — atribuce povinná, nekomerční použití dle [oss.exercisedb.dev/docs](https://oss.exercisedb.dev/docs)
- **Flutter** — BSD licence
- **Supabase** — podle podmínek služby

---

## Odkazy

- [Flutter dokumentace](https://docs.flutter.dev/)
- [Supabase dokumentace](https://supabase.com/docs)
- [ExerciseDB API](https://oss.exercisedb.dev/docs)
