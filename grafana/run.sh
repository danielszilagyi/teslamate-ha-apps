#!/bin/sh
set -eu
opts=/data/options.json
export DATABASE_USER=teslamate DATABASE_NAME=teslamate DATABASE_PORT=5432
DATABASE_HOST=$(jq -er '.database_host | select(length > 0)' "$opts")
DATABASE_PASS=$(jq -er '.database_password | select(length > 0)' "$opts")
GF_SECURITY_ADMIN_PASSWORD=$(jq -er '.admin_password | select(length > 0)' "$opts")
export DATABASE_HOST DATABASE_PASS GF_SECURITY_ADMIN_PASSWORD
export GF_PATHS_DATA=/data/grafana GF_PATHS_PLUGINS=/data/grafana/plugins
mkdir -p "$GF_PATHS_DATA" "$GF_PATHS_PLUGINS"
chown -R 472:0 "$GF_PATHS_DATA"
for i in $(seq 1 60); do
  if nc -z -w 2 "$DATABASE_HOST" "$DATABASE_PORT"; then
    if command -v su-exec >/dev/null; then
      exec su-exec 472:0 /run.sh "$@"
    else
      exec gosu 472:0 /run.sh "$@"
    fi
  fi
  sleep 2
done
echo "Database unavailable; check hostname and PostgreSQL app" >&2
exit 1
