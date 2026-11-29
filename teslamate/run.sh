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
  if [ "$(jq -r '.mqtt_mode // "supervisor"' "$opts")" = supervisor ]; then
    echo "Discovering MQTT via Supervisor"
    if ! mqtt=$(curl --fail --silent --show-error --connect-timeout 5 --max-time 15 \
      -H "Authorization: Bearer ${SUPERVISOR_TOKEN:?Missing Supervisor token}" \
      http://supervisor/services/mqtt); then
      echo "MQTT discovery failed; start the Mosquitto app or select manual MQTT mode" >&2
      exit 1
    fi
    MQTT_HOST=$(printf '%s' "$mqtt" | jq -er '.data.host | strings | select(length > 0)')
    MQTT_PORT=$(printf '%s' "$mqtt" | jq -er '.data.port')
    MQTT_USERNAME=$(printf '%s' "$mqtt" | jq -er '.data.username | strings | select(length > 0)')
    MQTT_PASSWORD=$(printf '%s' "$mqtt" | jq -er '.data.password | strings | select(length > 0)')
    unset mqtt
  else
    MQTT_HOST=$(get '.mqtt_host | select(length > 0)')
    MQTT_PORT=$(get '.mqtt_port')
    MQTT_USERNAME=$(jq -r '.mqtt_username' "$opts")
    MQTT_PASSWORD=$(jq -r '.mqtt_password' "$opts")
  fi
  export MQTT_HOST MQTT_PORT MQTT_USERNAME MQTT_PASSWORD
else
  export DISABLE_MQTT=true
fi
unset SUPERVISOR_TOKEN
# Preserve upstream database migration and startup behavior.
cd /opt/app
if command -v su-exec >/dev/null; then
  exec su-exec nonroot:nonroot /bin/sh /entrypoint.sh "$@"
else
  exec gosu nonroot:nonroot /bin/sh /entrypoint.sh "$@"
fi
