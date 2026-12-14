#!/usr/bin/env bash
# Applica migrazioni + seed su un Postgres temporaneo e lancia i test SQL. Non tocca Supabase.
set -euo pipefail
cd "$(dirname "$0")/../.."
PGBIN=$(ls -d /usr/lib/postgresql/*/bin | sort -V | tail -1)
TMP=$(mktemp -d)
PORT=54329
RUN="bash -c"
if [ "$(id -u)" = "0" ]; then chown postgres "$TMP"; RUN="su postgres -s /bin/bash -c"; fi
cleanup() { $RUN "$PGBIN/pg_ctl -D $TMP/data stop -m immediate >/dev/null 2>&1 || true"; rm -rf "$TMP"; }
trap cleanup EXIT
$RUN "$PGBIN/initdb -D $TMP/data -A trust >/dev/null"
$RUN "$PGBIN/pg_ctl -D $TMP/data -o '-p $PORT -k $TMP' -l $TMP/log -w start >/dev/null"
PSQL="psql -h $TMP -p $PORT -U postgres -d postgres -v ON_ERROR_STOP=1 -q"
for f in supabase/migrations/*.sql supabase/seed.sql supabase/tests/*.test.sql; do
  echo "→ $f"; $PSQL -f "$f"
done
