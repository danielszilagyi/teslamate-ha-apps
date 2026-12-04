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
  MQTT_HOME_ASSISTANT_DISCOVERY=$(jq -r '.mqtt_home_assistant_discovery != false' "$opts")
  MQTT_HOME_ASSISTANT_DISCOVERY_PREFIX=$(jq -r '.mqtt_home_assistant_discovery_prefix // "homeassistant"' "$opts")
  export MQTT_HOME_ASSISTANT_DISCOVERY MQTT_HOME_ASSISTANT_DISCOVERY_PREFIX
  discovery_url=$(jq -r '.mqtt_home_assistant_discovery_url // ""' "$opts")
  unset MQTT_HOME_ASSISTANT_DISCOVERY_URL
  if [ -n "$discovery_url" ]; then
    export MQTT_HOME_ASSISTANT_DISCOVERY_URL="$discovery_url"
  fi
  unset discovery_url
else
  export DISABLE_MQTT=true
fi
# Use a neutral URL prefix; nginx translates it per listener.
export URL_PATH=/__ha_app_prefix__ HTTP_BINDING_ADDRESS=127.0.0.1 PORT=4001
unset SUPERVISOR_TOKEN
# Preserve upstream database migration and startup behavior.
cd /opt/app
if command -v su-exec >/dev/null; then
  su-exec nonroot:nonroot /bin/sh /entrypoint.sh "$@" &
else
  gosu nonroot:nonroot /bin/sh /entrypoint.sh "$@" &
fi
teslamate_pid=$!
nginx -c /etc/teslamate-nginx.conf -g "daemon off;" &
nginx_pid=$!
trap 'kill "$teslamate_pid" "$nginx_pid" 2>/dev/null || true' EXIT
trap 'exit 0' TERM INT
while kill -0 "$teslamate_pid" 2>/dev/null && kill -0 "$nginx_pid" 2>/dev/null; do sleep 1; done
exit 1
