#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
opts=/data/options.json
export DATABASE_USER=teslamate DATABASE_NAME=teslamate DATABASE_PORT=5432
echo "Reading Grafana configuration..."
required_option() {
  if ! value=$(jq -er --arg key "$1" '.[$key] | strings | select(length > 0)' "$opts"); then
    echo "ERROR: Required configuration option '$1' is missing or empty." >&2
    return 1
  fi
  printf '%s' "$value"
}
DATABASE_HOST=$(required_option database_host)
DATABASE_PASS=$(required_option database_password)
GF_SECURITY_ADMIN_PASSWORD=$(required_option admin_password)
export DATABASE_HOST DATABASE_PASS GF_SECURITY_ADMIN_PASSWORD
export GF_PATHS_DATA=/data/grafana GF_PATHS_PLUGINS=/data/grafana/plugins
echo "Preparing Grafana data directory..."
mkdir -p "$GF_PATHS_DATA" "$GF_PATHS_PLUGINS"
chown -R 472:0 "$GF_PATHS_DATA"
# Use a neutral URL prefix; nginx translates it per listener.
unset SUPERVISOR_TOKEN
export GF_SERVER_ROOT_URL="http://localhost:3001/__ha_app_prefix__/"
export GF_SERVER_HTTP_PORT=3001 GF_SERVER_SERVE_FROM_SUB_PATH=false GF_SERVER_HTTP_ADDR=127.0.0.1
export GF_SECURITY_ALLOW_EMBEDDING=true GF_AUTH_PROXY_ENABLED=true
export GF_AUTH_PROXY_HEADER_NAME=X-TeslaMate-User GF_AUTH_PROXY_HEADER_PROPERTY=username
export GF_AUTH_PROXY_AUTO_SIGN_UP=false GF_AUTH_PROXY_WHITELIST=127.0.0.1
export GF_AUTH_BASIC_ENABLED=true GF_AUTH_DISABLE_LOGIN_FORM=false
export GF_AUTH_DISABLE_SIGNOUT_MENU=false GF_AUTH_ANONYMOUS_ENABLED=false
export GF_SERVER_ENABLE_GZIP=false GF_USERS_ALLOW_SIGN_UP=false
echo "Waiting for PostgreSQL at $DATABASE_HOST:$DATABASE_PORT..."
for _ in $(seq 1 60); do
  if nc -z -w 2 "$DATABASE_HOST" "$DATABASE_PORT"; then
    echo "PostgreSQL is reachable. Starting Grafana..."
    su-exec 472:0 /run.sh "$@" &
    grafana_pid=$!
    echo "Starting Nginx..."
    nginx -c /etc/teslamate-nginx.conf -g "daemon off;" &
    nginx_pid=$!
    # Invoked indirectly by the EXIT trap.
    # shellcheck disable=SC2329
    cleanup() {
      trap '' TERM INT
      kill "$grafana_pid" "$nginx_pid" 2>/dev/null || true
      wait "$grafana_pid" 2>/dev/null || true
      wait "$nginx_pid" 2>/dev/null || true
    }
    trap cleanup EXIT
    trap 'echo "Stopping Grafana and Nginx..."; exit 0' TERM INT
    while kill -0 "$grafana_pid" 2>/dev/null && kill -0 "$nginx_pid" 2>/dev/null; do sleep 1; done
    exit 1
  fi
  sleep 2
done
echo "Database unavailable; check hostname and PostgreSQL app" >&2
exit 1
