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
# Supervisor provides the installation-specific ingress path.
info=$(curl -fsS --max-time 15 -H "Authorization: Bearer ${SUPERVISOR_TOKEN:?}" http://supervisor/addons/self/info)
ingress=$(printf '%s' "$info" | jq -er '.data.ingress_url | strings | select(startswith("/"))')
unset info SUPERVISOR_TOKEN
export GF_SERVER_ROOT_URL="http://localhost:3000${ingress%/}/"
export GF_SERVER_SERVE_FROM_SUB_PATH=false GF_SERVER_HTTP_ADDR=127.0.0.1
export GF_SECURITY_ALLOW_EMBEDDING=true GF_AUTH_PROXY_ENABLED=true
export GF_AUTH_PROXY_HEADER_NAME=X-TeslaMate-User GF_AUTH_PROXY_HEADER_PROPERTY=username
export GF_AUTH_PROXY_AUTO_SIGN_UP=false GF_AUTH_PROXY_WHITELIST=127.0.0.1
export GF_AUTH_BASIC_ENABLED=false GF_AUTH_DISABLE_LOGIN_FORM=true
export GF_AUTH_DISABLE_SIGNOUT_MENU=true
# Proxy is accessible only to Supervisor; Grafana is loopback-only.
for i in $(seq 1 60); do
  if nc -z -w 2 "$DATABASE_HOST" "$DATABASE_PORT"; then
    if command -v su-exec >/dev/null; then
      su-exec 472:0 /run.sh "$@" &
    else
      gosu 472:0 /run.sh "$@" &
    fi
    grafana_pid=$!
    nginx -c /etc/teslamate-nginx.conf -g "daemon off;" &
    nginx_pid=$!
    trap 'kill "$grafana_pid" "$nginx_pid" 2>/dev/null || true' TERM INT EXIT
    while kill -0 "$grafana_pid" 2>/dev/null && kill -0 "$nginx_pid" 2>/dev/null; do sleep 1; done
    exit 1
  fi
  sleep 2
done
echo "Database unavailable; check hostname and PostgreSQL app" >&2
exit 1
