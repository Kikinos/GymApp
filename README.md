# GymLog

Fitness aplikace pro plánování tréninků, zaznamenávání sérií v reálném čase, sledování historie a osobních rekordů. Ročníkový projekt ve **Flutteru** s **Clean Architecture**, **Riverpod**, **Supabase** a **ExerciseDB API**.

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
- Profil se statistikami, nastavením (tmavý/světlý režim, kg/lbs, výchozí pauza)
- Lokální notifikace (odpočinek mezi sériemi, volitelná připomínka s vlastním časem)

### Rutiny
- Vytváření, úprava a mazání rutin
- Přidávání cviků z katalogu ExerciseDB (celá obrazovka s filtry)
- Plán sérií po cviku — váha a opakování na každý řádek, přidávání/odebírání sérií
- Řazení rutin v seznamu (drag handle)
- Offline-first ukládání a synchronizace s Supabase (Isar cache)

### Aktivní trénink
- Spuštění z rutiny nebo obnovení nedokončeného draftu
- Logování sérií (váha, opakování), odpočítávač pauzy
- Detekce osobních rekordů (PR banner)
- Statický náhled cviku u názvu (bez animovaného GIFu během tréninku)
- Autosave při přepnutí aplikace na pozadí

### Domů, historie, katalog
- Dashboard — poslední trénink, týdenní přehled, osobní rekordy
- Chronologická historie dokončených tréninků s detailem sérií
- Katalog ~1 500 cviků — abecední řazení, filtr svalových skupin, stránkování, cache

---

## Technologie

| Oblast | Nástroj |
|--------|---------|
| Framework | [Flutter](https://flutter.dev) 3.5+ |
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

- **Flutter SDK** 3.5+ (`flutter --version`)
- **Supabase projekt** (viz [Konfigurace Supabase](#konfigurace-supabase))
- Soubor `.env` s URL a anon klíčem

Další nástroje podle cílové platformy:

| Platforma | Co je potřeba |
|-----------|----------------|
| Windows | Visual Studio Build Tools — workload *Desktop development with C++*, režim vývojáře |
| Linux | `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev` |
| Web | Chrome nebo Chromium |
| Android / iOS | Android Studio nebo Xcode (`flutter doctor`) |

Na webu není persistentní Isar cache — data rutin a historie jdou přes Supabase.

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

   Stav databáze pak ověří [`supabase/verify_schema.sql`](supabase/verify_schema.sql): vlož ho do SQL Editoru a spusť — vrátí tabulku kontrol (struktura, práva, RLS, konzistence rekordů a zkušební uložení rutiny i tréninku, které se na konci vrátí). Nic v databázi nezmění.
3. V **Authentication → Providers** zapni **Email**.
4. Z **Project Settings → API** zkopíruj **Project URL** a **anon public** klíč do `.env`.

### Datový model

```mermaid
erDiagram
    auth_users ||--|| profiles : "1:1"
    profiles ||--o{ routines : vlastní
    profiles ||--o{ workout_sessions : vlastní
    profiles ||--o{ personal_records : vlastní
    routines ||--o{ routine_exercises : obsahuje
    routine_exercises ||--o{ routine_exercise_sets : "plán sérií"
    routines |o--o{ workout_sessions : "vznikl z (SET NULL)"
    workout_sessions ||--o{ logged_sets : obsahuje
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
    logged_sets {
        uuid id PK
        uuid session_id FK
        text exercise_id "ID v ExerciseDB"
        text exercise_name "snímek"
        int exercise_order "UNIQUE se session_id a set_number"
        int set_number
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
```

| Tabulka | Účel |
|---------|------|
| `profiles` | Uživatelské jméno, 1:1 k účtu (zakládá trigger po registraci) |
| `routines` | Šablona tréninku (rutina) |
| `routine_exercises` | Cvik v rutině a jeho pořadí |
| `routine_exercise_sets` | Plánovaná série cviku (opakování, váha) |
| `workout_sessions` | Dokončený trénink — vzniká až při dokončení (RPC `finish_workout`) |
| `logged_sets` | Odcvičená série |
| `personal_records` | Osobní rekord cviku — odvozená tabulka, počítá ji databáze |

**Rozhodnutí v návrhu**

- **Katalog cviků není v databázi.** Cviky pocházejí z externího API ExerciseDB, `exercise_id` je jejich ID bez cizího klíče. Název (a u rutiny obrázek) se proto ukládá jako **snímek v době uložení** — historie má ukazovat, co uživatel cvičil, i když se katalog změní. Stejně `workout_sessions.routine_name` zůstává i po přejmenování nebo smazání rutiny.
- **`personal_records` je odvozená tabulka** (materializovaný agregát nad `logged_sets`). Zapisuje ji výhradně funkce `refresh_personal_records` volaná triggery, klient ji jen čte. Rekord = série s nejvyšším odhadem 1RM (Epley); u cviků bez váhy nejvíc opakování.
- **`duration_seconds`** je čistý čas podle stopek aplikace, a proto může být kratší než `finished_at − started_at`, nikdy delší (CHECK).
- **Atomické ukládání**: trénink i rutina se ukládají jedním voláním RPC v jedné transakci — buď celé, nebo vůbec. Opakované odeslání tréninku série nezdvojí.
- **Unikátnost jména hlídá jen databáze** (unikátní index bez ohledu na velikost písmen). Aplikace se předem neptá, zda je jméno volné — rovnou ho uloží a obsazené jméno pozná z chyby. Kontrola a uložení jsou tak jeden krok bez souběhu.
- **API = schéma `public`, vnitřnosti = schéma `private`.** V `public` jsou jen tabulky a funkce, které aplikace volá (`finish_workout`, `save_routine`, `get_profile_stats`). Triggery a přepočet rekordů jsou v `private`, které PostgREST nevystavuje. Nepřihlášený uživatel (`anon`) nemá práva na žádnou tabulku ani funkci aplikace.
- **Váhy jsou vždy v kg**; přepočet na lb dělá jen zobrazení.
- Podrobný popis sloupců je přímo ve schématu (`COMMENT ON`), v Supabase je vidět v Table Editoru.

Na všech tabulkách je zapnuté **RLS** — uživatel vidí a mění jen vlastní data. Tabulky bez `user_id` (`routine_exercises`, `routine_exercise_sets`, `logged_sets`) ověřují vlastnictví přes nadřazenou rutinu nebo trénink.

---

## Architektura

```
GymApp/
├── lib/
│   ├── app/                    # GymLogApp (MaterialApp.router)
│   ├── core/
│   │   ├── constants/          # barvy, řetězce
│   │   ├── router/             # GoRouter, auth redirect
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
│       ├── screens/
│       └── widgets/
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
| **Historie** | Seznam dokončených tréninků, detail se sériemi |
| **Profil** | Statistiky, nastavení, odhlášení |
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

Pokrývá mimo jiné detekci osobních rekordů, start tréninku z rutiny a widgety rutin a sérií.

---

## Řešení problémů

| Problém | Řešení |
|---------|--------|
| `flutter` není příkaz | Přidej Flutter do PATH a restartuj terminál |
| Symlinky na Windows | Zapni režim vývojáře |
| Chybí C++ toolchain | Visual Studio Build Tools — Desktop development with C++ |
| Přihlášení nefunguje | Zkontroluj `.env`, migrace a Email provider v Supabase |
| Rutiny bez cviků po uložení | Spusť obě SQL migrace (sloupec `sets` v `routine_exercises`) |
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
