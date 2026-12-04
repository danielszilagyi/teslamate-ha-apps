# TeslaMate Home Assistant Apps

Unofficial, independently maintained Home Assistant OS (HAOS) apps for [TeslaMate](https://github.com/teslamate-org/teslamate), PostgreSQL and TeslaMate Grafana. The apps use thin wrappers around upstream Docker images and are managed by Home Assistant Supervisor. No Docker Compose or separately managed containers are required.

## Features

- Dedicated PostgreSQL 18 database with persistent storage and early startup.
- Official TeslaMate and TeslaMate Grafana images, including upstream dashboards.
- Native Supervisor ingress and administrator-only sidebar panels.
- Optional direct HTTP access alongside ingress (TeslaMate port 4000, Grafana port 3000).
- Automatic MQTT broker discovery and authentication through Supervisor, with manual broker configuration also supported.
- Home Assistant MQTT device and entity discovery, enabled by default.
- Persistent database and Grafana storage included in Home Assistant app backups.

## Apps

| App | Documentation | Changelog |
| --- | --- | --- |
| TeslaMate | [Configuration](teslamate/DOCS.md) | [Changelog](teslamate/CHANGELOG.md) |
| TeslaMate PostgreSQL | [Configuration and upgrades](postgres/DOCS.md) | [Changelog](postgres/CHANGELOG.md) |
| TeslaMate Grafana | [Configuration](grafana/DOCS.md) | [Changelog](grafana/CHANGELOG.md) |

## Installation

Add this repository to Settings → Apps → App store → Repositories:

```text
https://github.com/danielszilagyi/teslamate-ha-apps
```

1. Install TeslaMate PostgreSQL, set a strong unique database password and start it.
2. Find its internal hostname on the app's Info page (typically a repository hash followed by the slug, with hyphens). Use that exact hostname in both other apps.
3. Start the Home Assistant Mosquitto app if using Supervisor-managed MQTT.
4. Install TeslaMate. Set the database hostname, password and a stable random encryption key (e.g. `openssl rand -hex 32`). Leave MQTT mode set to supervisor for HA Mosquitto. Start it.
5. Install TeslaMate Grafana, configure the same database connection and a non-empty, unique Grafana admin password, then start it.
6. Open TeslaMate and Grafana through their respective Open Web UI or Show in sidebar controls. Complete TeslaMate's upstream token authentication flow.

MQTT discovery is enabled by default. You may set a custom discovery prefix and optional TeslaMate URL in the app configuration, or disable discovery to avoid duplicating manually configured entities. For an external broker select manual MQTT mode and configure the connection. MQTT can also be disabled entirely.

## Migrating an existing Docker Compose installation

A migration from a Raspberry Pi Docker Compose deployment to these HAOS apps has been completed successfully, preserving PostgreSQL history, Tesla authentication and Grafana's existing SQLite database.

- Stop the source TeslaMate and Grafana containers before exporting their data. Leave the source PostgreSQL running for the dump.
- Export the TeslaMate database with `pg_dump -Fc --no-owner --no-acl` and restore with `pg_restore` into an empty destination database. Check PostgreSQL major-version compatibility and compare row counts before starting TeslaMate.
- Preserve the original TeslaMate encryption key exactly; it is required to decrypt existing Tesla credentials.
- With Grafana stopped, copy its persistent data directory (normally `/var/lib/grafana`) into the destination Grafana app's `/data/grafana`. Preserve the destination's original directory as a rollback option. The wrapper corrects ownership at startup.
- Verify Grafana's data source hostname, port, database name, username and password in the UI after importing SQLite, and run Save & test. The existing Grafana login remains valid; a non-empty admin password is still required in the HA app configuration. Preserve any custom Grafana secret key used for encrypted data source credentials.
- Verify historical and live vehicle data, dashboards, MQTT entities and both access methods before retiring the source installation. Never run both TeslaMate instances against the same vehicle during migration.

Keep the original Compose stack and volumes intact until the destination has been verified and backed up.

## PostgreSQL upgrades

PostgreSQL is currently pinned to major version 18. A manual PostgreSQL 17 to 18 migration has been completed successfully on an existing installation.

Existing PostgreSQL 17 installations must follow the [major-version migration instructions](postgres/DOCS.md) before enabling the major-upgrade option. The old data directory is retained for safety. Remove it only after confirming the active data directory, validating the restored database and securing a fresh backup.

## Storage and security

PostgreSQL and Grafana persist under their respective /data directories. Include all three apps in HA backups; also make regular logical PostgreSQL dumps and retain the TeslaMate encryption key securely. Stop database writers and the database itself before taking a consistent filesystem backup.

TeslaMate and Grafana use ingress by default. Both panels are restricted to HA administrators. Optional direct HTTP ports 4000 and 3000 can be enabled independently in each app's Configuration → Network section; ingress remains enabled. Direct Grafana access requires its own login, while Grafana ingress uses the existing admin account through the trusted proxy.

**Direct TeslaMate access is unauthenticated.** Restrict it to trusted networks and do not forward either port to the Internet. Host port mappings are not LAN firewall rules.

## Project status

The apps are running on two independent HAOS installations, including a migrated production TeslaMate stack. PostgreSQL major-version migration, MQTT discovery and Grafana data migration have been exercised in real deployments.

This is an independently maintained deployment method, not an officially supported installation method of the TeslaMate project. TeslaMate and Grafana use rolling upstream `latest` tags; rebuilding an app can pull a newer upstream image. PostgreSQL remains pinned to its major version. The apps declare amd64 and aarch64 support, subject to upstream image availability. Not every architecture, upgrade path or backup/restore scenario has been tested.

Report packaging or Home Assistant integration issues in this repository.
