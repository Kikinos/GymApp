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
- Registrace a přihlášení (e-mail + heslo, magic link přes Supabase Auth)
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
2. V **SQL Editor** spusť migrace v tomto pořadí:
   - [`supabase/migrations/20250617000000_initial_schema.sql`](supabase/migrations/20250617000000_initial_schema.sql)
   - [`supabase/migrations/20250617120000_routine_exercise_sets.sql`](supabase/migrations/20250617120000_routine_exercise_sets.sql)
3. V **Authentication → Providers** zapni **Email** (a volitelně Magic Link).
4. Z **Project Settings → API** zkopíruj **Project URL** a **anon public** klíč do `.env`.

### Databázové tabulky

| Tabulka | Účel |
|---------|------|
| `profiles` | Uživatelské jméno (trigger po registraci) |
| `routines` + `routine_exercises` | Šablony tréninků včetně JSON sérií (`sets`) |
| `workout_sessions` | Dokončené / probíhající tréninky |
| `logged_sets` | Zalogované série |
| `personal_records` | Osobní rekordy (automatický trigger) |

Na všech tabulkách je zapnuté **RLS** — uživatel vidí jen vlastní data.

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
