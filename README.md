# GymLog

Mobilní a desktopová fitness aplikace pro plánování tréninků, zaznamenávání sérií v reálném čase, sledování historie a osobních rekordů. Školní ročníkový projekt postavený ve **Flutteru** s **Clean Architecture**, **Riverpod**, **Supabase** a **ExerciseDB API**.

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
- Lokální notifikace (odpočinek mezi sériemi, volitelná ranní připomínka)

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

**Platformy:** Windows, Web, Android, iOS (dle `flutter doctor`)

---

## Požadavky

### Povinné
- **Flutter SDK** 3.5+ (`flutter --version`)
- **Supabase projekt** (zdarma na [supabase.com](https://supabase.com))
- Soubor `.env` s URL a anon klíčem (viz níže)

### Windows desktop (`flutter run -d windows`)
- Visual Studio Build Tools 2022 — workload **Desktop development with C++**
- Režim vývojáře ve Windows (kvůli symlinkům)

### Android / iOS
- Android Studio nebo Xcode dle `flutter doctor`

---

## Instalace a spuštění

### 1. Přejdi do projektu

```powershell
cd "c:\Skola\VS Code\rocnikovy-projekt\GymApp"
```

### 2. Závislosti a generátory

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

> `build_runner` je potřeba pro Isar schémata v `lib/data/datasources/local/`.

### 3. Konfigurace prostředí

Zkopíruj `.env.example` jako `.env` a vyplň hodnoty:

```powershell
copy .env.example .env
```

```env
SUPABASE_URL=https://xxxx.supabase.co
SUPABASE_ANON_KEY=eyJ...
EXERCISEDB_API_KEY=
```

`EXERCISEDB_API_KEY` je volitelný — bezplatné API na `oss.exercisedb.dev` funguje i bez klíče.

### 4. Spuštění

```powershell
flutter run -d windows
```

Další platformy:

```powershell
flutter devices
flutter run -d chrome
flutter run -d android
```

### Užitečné příkazy

| Příkaz | Popis |
|--------|-------|
| `r` | Hot reload |
| `R` | Hot restart (po větších změnách routeru/auth) |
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
│   │   └── repositories/     # implementace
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

```powershell
flutter test
```

Aktuálně pokrývá mimo jiné:
- detekci osobních rekordů (`check_personal_record_test`)
- start tréninku z rutiny (`start_workout_test`)
- widgety rutin a sérií (`routine_card_test`, `set_row_test`)

---

## Řešení problémů

| Problém | Řešení |
|---------|--------|
| `flutter` není příkaz | Přidej Flutter do PATH, restartuj terminál |
| Symlink support (Windows) | Zapni režim vývojáře |
| Chybí VS toolchain | Nainstaluj C++ desktop workload, nebo `flutter run -d chrome` |
| Přihlášení nefunguje | Zkontroluj `.env`, migrace v Supabase, Email provider |
| Rutiny bez cviků po uložení | Spusť obě SQL migrace (sloupec `sets` v `routine_exercises`) |
| Cviky se nenačítají | Internet; otestuj `https://oss.exercisedb.dev/api/v1/exercises?limit=1` |
| Bliká login po startu | Plný restart aplikace (`R` nebo znovu `flutter run`) |
| GIFy 404 | Chybějící soubor na CDN ExerciseDB — zobrazí se placeholder |

---

## Licence a atribuce

- **Školní ročníkový projekt**
- **ExerciseDB V1** — atribuce povinná, nekomerční použití dle [oss.exercisedb.dev/docs](https://oss.exercisedb.dev/docs)
- **Flutter** — BSD licence
- **Supabase** — podle podmínek služby

---

## Odkazy

- [Zadání projektu](../Fitness%20app.md)
- [Flutter dokumentace](https://docs.flutter.dev/)
- [Supabase dokumentace](https://supabase.com/docs)
- [ExerciseDB API](https://oss.exercisedb.dev/docs)
