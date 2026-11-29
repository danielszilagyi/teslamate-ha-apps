#!/bin/sh
set -eu
export POSTGRES_USER=teslamate POSTGRES_DB=teslamate PGDATA=/data/postgres
POSTGRES_PASSWORD=$(jq -er '.database_password | select(length > 0)' /data/options.json)
export POSTGRES_PASSWORD
exec /usr/local/bin/docker-entrypoint.sh "$@"
