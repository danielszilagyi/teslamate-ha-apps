#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
export POSTGRES_USER=teslamate POSTGRES_DB=teslamate PGDATA=/data/postgres18
POSTGRES_PASSWORD=$(jq -er '.database_password | select(length > 0)' /data/options.json)
export POSTGRES_PASSWORD
# Never silently initialize an empty database over an existing major-version installation.
if [ -f /data/postgres/PG_VERSION ] && [ ! -f "$PGDATA/PG_VERSION" ]; then
  if [ "$(jq -r '.allow_major_upgrade == true' /data/options.json)" != true ]; then
    echo "Existing PostgreSQL data detected. Follow the documented major-version migration procedure before enabling allow_major_upgrade." >&2
    exit 1
  fi
  echo "Initializing PostgreSQL 18 for manual logical restore; previous data directory is retained."
fi
exec /usr/local/bin/docker-entrypoint.sh "$@"
