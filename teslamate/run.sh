#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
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
# Use the actual Supervisor ingress path for Phoenix route validation.
echo "Discovering canonical ingress path..."
if ! ingress_info=$(curl --fail --silent --show-error --connect-timeout 5 --max-time 15 \
  -H "Authorization: Bearer ${SUPERVISOR_TOKEN:?Missing Supervisor token}" \
  http://supervisor/addons/self/info); then
  echo "ERROR: Cannot retrieve Supervisor ingress information." >&2
  exit 1
fi
if ! URL_PATH=$(printf '%s' "$ingress_info" | jq -er '
  .data.ingress_entry | strings | select(test("^/api/hassio_ingress/[A-Za-z0-9_-]+$"))
'); then
  echo "ERROR: Missing or invalid Supervisor ingress path." >&2
  exit 1
fi
unset ingress_info
export URL_PATH HTTP_BINDING_ADDRESS=127.0.0.1 PORT=4001
# Only validated URL-safe characters are interpolated into the proxy template.
# Do not log the ingress identifier.
(
  umask 077
  sed "s|__CANONICAL_INGRESS_PATH__|$URL_PATH|g" /etc/teslamate-nginx.conf > /tmp/vehicle-logger-nginx.conf
)
nginx -t -c /tmp/vehicle-logger-nginx.conf

unset SUPERVISOR_TOKEN
# Preserve upstream database migration and startup behavior.
cd /opt/app
gosu nonroot:nonroot /bin/sh /entrypoint.sh "$@" &
teslamate_pid=$!
nginx -c /tmp/vehicle-logger-nginx.conf -g "daemon off;" &
nginx_pid=$!
# Invoked indirectly by the EXIT trap.
# shellcheck disable=SC2329
cleanup() {
  trap '' TERM INT
  kill "$teslamate_pid" "$nginx_pid" 2>/dev/null || true
  wait "$teslamate_pid" 2>/dev/null || true
  wait "$nginx_pid" 2>/dev/null || true
}
trap cleanup EXIT
trap 'echo "Stopping TeslaMate and Nginx..."; exit 0' TERM INT
while kill -0 "$teslamate_pid" 2>/dev/null && kill -0 "$nginx_pid" 2>/dev/null; do sleep 1; done
exit 1
