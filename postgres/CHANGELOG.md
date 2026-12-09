# Changelog

## 0.2.3
- Remove redundant Supervisor defaults from the app configuration; behavior is unchanged.

## 0.2.2
- Set startup script permissions directly when copying it into the image.

## 0.2.1
- Pin the PostgreSQL base image to 18.7-alpine.
- Track PostgreSQL 18 minor releases with Renovate; major upgrades remain manual.

## 0.2.0
- Upgrade the PostgreSQL image from major version 17 to 18.
- Store PostgreSQL 18 data under /data/postgres18.
- Retain the previous PostgreSQL 17 data directory.
- Require explicit major-upgrade opt-in when an existing installation needs a new cluster.
- Document the manual dump-and-restore migration.

**Breaking change:** PostgreSQL 17 data files cannot be opened directly by PostgreSQL 18. Existing installations must follow the migration instructions in DOCS.md before enabling the major-upgrade option. Fresh installations do not require migration.

## 0.1.1
- Start PostgreSQL in the Supervisor system stage, before TeslaMate and Grafana.
- Allow 60 seconds for graceful shutdown.

## 0.1.0
- Initial Home Assistant app packaging using PostgreSQL 17.
- Persist database files under /data/postgres.
- Configure the dedicated TeslaMate database and password.
