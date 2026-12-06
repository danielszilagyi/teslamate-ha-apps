# Migrating existing HAOS installations

The new app IDs use `vehicle_logger`, `vehicle_logger_grafana` and `vehicle_logger_postgres`. Supervisor derives the repository prefix from the registered URL; changing it creates distinct installed apps. Do not remove the old apps or repository until the new installation has been verified.

## Preparation

1. Make a full Home Assistant backup, download it, retain the backup encryption key, and take a separate PostgreSQL logical dump. Record row counts and the original app boot/watchdog/auto-update settings. Preserve the original application encryption key.
2. Disable watchdog and automatic startup on the three old apps. Stop the logger and Grafana first, then stop PostgreSQL gracefully. Verify it shut down cleanly.
3. Add the new repository URL `https://github.com/danielszilagyi/vehicle-logger-ha-apps` and install the three new apps without starting them. If Supervisor treats the URL as the existing repository, do not remove the old repository to force it; stop and use a logical restore to a separately installed destination instead.
4. Disable automatic startup and watchdog on the new apps too. Do not start them before migration. Ensure sufficient free disk space for a second copy of both data directories.

## Copy

Run from a trusted HA terminal app with `curl`, `jq`, Docker access (including `docker exec hassio_supervisor`) and a Supervisor token with manager/admin permissions. This is a privileged maintenance operation, not a normal application feature. Do not expose the token or enable shell tracing. Restore terminal protection after maintenance.

Download the script from the migration commit/branch you reviewed and run:

```sh
sh migrate.sh
sh migrate.sh --apply
```

The first invocation only checks installed IDs, app state, readable configuration and data paths. The second keeps both sets stopped, copies configuration through the Supervisor API, adjusts the database hostname, and copies the original PostgreSQL 18 and Grafana directories with permissions and ownership preserved. It refuses to overwrite an existing destination payload. It does not copy Supervisor's private metadata or delete old data. A partial failure may leave a partially configured or copied destination; inspect it before retrying and never delete source files.

Physical PostgreSQL copying requires the same major version, architecture and compatible PostgreSQL build/extensions, clean shutdown, no external tablespaces or WAL symlinks, and a fresh destination. If these conditions are uncertain, use the logical dump/restore method instead. The script checks the major-version marker and absence of postmaster.pid, but these checks alone cannot prove compatibility or database consistency.

## Verify and finish

- Start the new PostgreSQL app alone. Verify version, data directory and row counts against the source.
- Start the new logger and verify existing credentials, history, telemetry and MQTT discovery.
- Start new Grafana. In its data source settings, update the saved database hostname to the new PostgreSQL app's hostname and check the database name, user and password. Run Save & test. The copied SQLite database can retain the original data source configuration; the script intentionally does not edit it.
- Re-enable desired boot/watchdog/auto-update settings on the new apps. Verify ingress, direct ports and dashboards; update bookmarks and any references to the old ingress panel. Create and download a fresh backup.
- Only then uninstall the old apps and remove the old repository URL if appropriate.

For rollback, stop new logger and Grafana, then new PostgreSQL; restore original boot/watchdog settings and start the old database before its dependent apps. Do not run both loggers simultaneously. Data recorded after cutover is not automatically copied back.

The migration helper is not yet validated on a live HAOS installation. Test on one installation before migrating another.
