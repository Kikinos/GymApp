# PRogress — webová verze aplikace v Dockeru.
#
# 1. fáze: Flutter zbuildí web (stejná verze Flutteru jako při vývoji).
# 2. fáze: nginx servíruje hotové statické soubory.
#
# Klíče (SUPABASE_URL, SUPABASE_ANON_KEY, EXERCISEDB_API_KEY) se do image
# nezapékají: soubor assets/.env vytvoří kontejner při startu z proměnných
# prostředí (viz docker/40-write-env.sh).

FROM ghcr.io/cirruslabs/flutter:3.41.9 AS build

WORKDIR /app

# Závislosti zvlášť, aby se při změně kódu nestahovaly znovu.
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .

# .env je v pubspec.yaml uvedený jako asset, musí existovat i při buildu.
# Skutečné hodnoty doplní kontejner při startu.
RUN printf '# Hodnoty doplni kontejner pri startu.\n' > .env

# *.g.dart nejsou v gitu, vygenerují se (Isar schémata).
RUN dart run build_runner build --delete-conflicting-outputs \
 && flutter build web --release


FROM nginx:1.29-alpine

COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY docker/40-write-env.sh /docker-entrypoint.d/40-write-env.sh
RUN chmod +x /docker-entrypoint.d/40-write-env.sh

COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80
