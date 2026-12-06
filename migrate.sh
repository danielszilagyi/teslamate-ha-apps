#!/bin/sh
# Run in a trusted HA terminal app with Docker access and Supervisor manager/admin API access.
set -eu
umask 077
fail() { echo "ERROR: $*" >&2; exit 1; }
for cmd in curl jq docker; do command -v "$cmd" >/dev/null || fail "Missing $cmd"; done
: "${SUPERVISOR_TOKEN:?Run in a trusted terminal app with Supervisor API access}"
api() {
  method=$1; endpoint=$2; shift 2
  curl -fsS --max-time 120 -X "$method" -H "Authorization: Bearer $SUPERVISOR_TOKEN" \
    -H 'Content-Type: application/json' "http://supervisor$endpoint" "$@" |
    jq -ce 'if .result == "ok" then .data else error("Supervisor request failed") end'
}
info() { api GET "/addons/$1/info"; }
post() { api POST "/addons/$1/options" --data-binary @- >/dev/null; }
list=$(api GET /addons)
find_id() {
  printf '%s' "$list" | jq -er --arg suffix "$1" '
    [(.addons // .apps // [])[] | .slug | select(test("^[a-f0-9]{8}_" + $suffix + "$"))]
    | if length == 1 then .[0] else error("Expected exactly one installed app with slug " + $suffix) end'
}
old_pg=$(find_id teslamate_postgres)
old_gf=$(find_id teslamate_grafana)
old_tm=$(find_id teslamate)
new_pg=$(find_id vehicle_logger_postgres)
new_gf=$(find_id vehicle_logger_grafana)
new_tm=$(find_id vehicle_logger)
echo "PostgreSQL: $old_pg -> $new_pg"
echo "Grafana:    $old_gf -> $new_gf"
echo "Logger:     $old_tm -> $new_tm"
for id in "$old_pg" "$old_gf" "$old_tm" "$new_pg" "$new_gf" "$new_tm"; do
  state=$(info "$id" | jq -er .state)
  [ "$state" = stopped ] || fail "$id is $state; stop all six apps first"
done
# Use actual Supervisor hostname, not a guessed repository hash.
new_host=$(info "$new_pg" | jq -er '.hostname | strings | select(length > 0)')
echo "New database hostname: $new_host"
old_pg_info=$(info "$old_pg")
old_gf_info=$(info "$old_gf")
old_tm_info=$(info "$old_tm")
printf '%s' "$old_pg_info" | jq -e '.options.database_password | strings | length > 0' >/dev/null || fail "Cannot read original database password"
printf '%s' "$old_gf_info" | jq -e '.options.admin_password | strings | length > 0' >/dev/null || fail "Cannot read original Grafana configuration"
printf '%s' "$old_tm_info" | jq -e '.options.encryption_key | strings | length > 0' >/dev/null || fail "Cannot read original encryption key"
# Supervisor's internal /data mount is accessible through its own container.
# Copy only payload directories, not Supervisor-managed options.json or metadata.
copy_data() {
  docker exec hassio_supervisor sh -eu -c '
    old=$1; new=$2; payload=$3; mode=$4
    root=
    for candidate in /data/apps/data /data/addons/data; do
      if [ -d "$candidate/$old" ] && [ -d "$candidate/$new" ]; then
        [ -z "$root" ] || { echo "Ambiguous data roots" >&2; exit 1; }
        root=$candidate
      fi
    done
    [ -n "$root" ] || { echo "App data paths not found" >&2; exit 1; }
    src="$root/$old/$payload"; dst="$root/$new/$payload"
    [ -d "$src" ] && [ ! -L "$src" ] || exit 1
    [ ! -e "$dst" ] && [ ! -L "$dst" ] || { echo "Destination already exists: $dst" >&2; exit 1; }
    if [ "$payload" = postgres18 ]; then
      [ "$(cat "$src/PG_VERSION")" = 18 ] || exit 1
      [ ! -e "$src/postmaster.pid" ] || { echo "Database was not cleanly stopped" >&2; exit 1; }
      [ -z "$(find "$src" -type l -print)" ] || { echo "PostgreSQL contains symlinks; manual migration required" >&2; exit 1; }
    fi
    if [ "$mode" = apply ]; then
      stage=$(mktemp -d "$root/$new/.migration.XXXXXX")
      cp -a "$src" "$stage/"
      mv "$stage/$payload" "$dst"
      rmdir "$stage"
    fi
  ' sh "$1" "$2" "$3" "$4"
}
copy_data "$old_pg" "$new_pg" postgres18 check
copy_data "$old_gf" "$new_gf" grafana check
case "${1:-}" in
  "") echo "Preflight passed. No changes made. Run with --apply after making backups."; exit 0 ;;
  --apply) ;;
  *) fail "Usage: $0 [--apply]" ;;
esac
[ "$#" -eq 1 ] || fail "Usage: $0 [--apply]"
# Keep both sets disabled during the transition; never start either automatically.
for id in "$old_tm" "$old_gf" "$old_pg" "$new_tm" "$new_gf" "$new_pg"; do
  printf '%s' '{"boot":"manual","watchdog":false,"auto_update":false}' | post "$id"
  [ "$(info "$id" | jq -er .state)" = stopped ] || fail "$id is not stopped"
done
# Copy Supervisor options through its API; preserve secrets and optional network mappings.
printf '%s' "$old_pg_info" | jq -c '{options:(.options | .allow_major_upgrade=false)}' | post "$new_pg"
printf '%s' "$old_gf_info" | jq -c --arg host "$new_host" '{options:(.options | .database_host=$host),network:.network}' | post "$new_gf"
printf '%s' "$old_tm_info" | jq -c --arg host "$new_host" '{options:(.options | .database_host=$host),network:.network}' | post "$new_tm"
copy_data "$old_pg" "$new_pg" postgres18 apply
copy_data "$old_gf" "$new_gf" grafana apply
echo "Migration copy complete. Old data retained. All apps remain stopped."
echo "Start new PostgreSQL, verify data, then start the new logger and dashboards."
echo "Update the saved Grafana data source hostname to $new_host and run Save & test."
echo "Restore boot/watchdog settings on the new apps only after validation."
