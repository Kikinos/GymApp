#!/bin/sh
# Spouští ho oficiální entrypoint nginx image před startem serveru.
# Zapíše konfiguraci, kterou aplikace čte přes flutter_dotenv (assets/.env).
set -eu

if [ -z "${SUPABASE_URL:-}" ] || [ -z "${SUPABASE_ANON_KEY:-}" ]; then
  echo "40-write-env.sh: CHYBA - chybi SUPABASE_URL nebo SUPABASE_ANON_KEY." >&2
  echo "40-write-env.sh: Spust kontejner s --env-file .env (nebo pres docker compose)." >&2
  exit 1
fi

cat > /usr/share/nginx/html/assets/.env <<EOF
SUPABASE_URL=${SUPABASE_URL}
SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}
EXERCISEDB_API_KEY=${EXERCISEDB_API_KEY:-}
EOF

echo "40-write-env.sh: konfigurace aplikace zapsana."
