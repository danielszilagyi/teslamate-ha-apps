# Vehicle Logger Database — unofficial app

**This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.**

This is an independently packaged PostgreSQL 18 container using the upstream PostgreSQL image with a custom startup wrapper. The database port is not published to the host. The dedicated database role has broad privileges; only trusted applications and administrators should receive its credentials. Protect backups, database passwords and the separate vehicle logger encryption key. Read the major-version migration instructions before upgrading an existing PostgreSQL 17 installation.

Set database_password before first start. Use the internal hostname from the Info page in TeslaMate and Grafana. Port 5432 is internal only. Changing the option after initialization does not change the existing database role password; rotate it in PostgreSQL as well. PostgreSQL 18 data is stored in /data/postgres18. Previous PostgreSQL 17 data in /data/postgres is retained but cannot be opened by PostgreSQL 18.

## Upgrade from PostgreSQL 17

Do not start TeslaMate or Grafana until the restore is verified. Disable their automatic startup and watchdog temporarily, then stop both apps. Keep PostgreSQL 17 running while exporting a custom-format dump using a privileged Docker shell (replace PG with the actual container name):

```sh
umask 077
docker exec "$PG" pg_dump -U teslamate -d teslamate -Fc --no-owner --no-acl > teslamate-pg17.dump
docker exec -i "$PG" pg_restore --list < teslamate-pg17.dump
```

Keep the dump outside the app data directory and make a separate HA backup of the stopped PostgreSQL 17 app. Save the backup encryption key. Ensure sufficient free disk space for both clusters and the dump. Upgrade the PostgreSQL app to 0.2.0. Existing installations must explicitly enable allow_major_upgrade to initialize a new empty PostgreSQL 18 cluster. Start PostgreSQL, verify version 18 and that the target database is empty, then restore:

```sh
docker exec -i "$PG" pg_restore -U teslamate -d teslamate --no-owner --no-acl --exit-on-error --single-transaction < teslamate-pg17.dump
docker exec "$PG" vacuumdb -U teslamate -d teslamate --analyze
```

Compare row counts with the source, turn allow_major_upgrade off, and only then start TeslaMate and Grafana and restore their boot/watchdog settings. The old data directory is intentionally not deleted. Rollback requires restoring the PostgreSQL 17 app version and its original data from backup; do not point PostgreSQL 17 at the new data directory. New installations without old data do not need allow_major_upgrade. This is a manual migration, not an automatic data conversion.

## Upstream attribution and support

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The application images are modified downstream container builds, not original upstream images. Upstream source: [TeslaMate](https://github.com/teslamate-org/teslamate). The upstream [license](https://github.com/teslamate-org/teslamate/blob/main/LICENSE), [NOTICE](https://github.com/teslamate-org/teslamate/blob/main/NOTICE) and [Trademark Policy](https://github.com/teslamate-org/teslamate/blob/main/TRADEMARK.md) apply as relevant; the upstream NOTICE is also reproduced in this repository. No trademark consent or upstream support is claimed. Report issues with this packaging to [this repository](https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues), not to the upstream maintainers. To obtain upstream support, reproduce the issue using an upstream-supported installation.
