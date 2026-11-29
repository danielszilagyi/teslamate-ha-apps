#!/bin/sh
set -eu
opts=/data/options.json
get() { jq -er "$1" "$opts"; }
export DATABASE_USER=teslamate DATABASE_NAME=teslamate DATABASE_PORT=5432
DATABASE_HOST=$(get '.database_host | select(length > 0)')
DATABASE_PASS=$(get '.database_password | select(length > 0)')
ENCRYPTION_KEY=$(get '.encryption_key | select(length > 0)')
export DATABASE_HOST DATABASE_PASS ENCRYPTION_KEY
if [ "$(jq -r '.mqtt_enabled' "$opts")" = true ]; then
  MQTT_HOST=$(get '.mqtt_host | select(length > 0)')
  MQTT_PORT=$(get '.mqtt_port')
  MQTT_USERNAME=$(jq -r '.mqtt_username' "$opts")
  MQTT_PASSWORD=$(jq -r '.mqtt_password' "$opts")
  export MQTT_HOST MQTT_PORT MQTT_USERNAME MQTT_PASSWORD
else
  export DISABLE_MQTT=true
fi
for i in $(seq 1 60); do
  if nc -z -w 2 "$DATABASE_HOST" "$DATABASE_PORT"; then
    exec "$@"
  fi
  sleep 2
done
echo "Database unavailable; check hostname and PostgreSQL app" >&2
exit 1
