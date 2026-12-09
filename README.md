# Vehicle Logger Home Assistant Apps

> **This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.**

Independent Home Assistant OS (HAOS) packaging for vehicle logging, dashboards and PostgreSQL. The application containers are locally built, modified derivatives of the upstream Docker images, not the original images. Home Assistant Supervisor manages their lifecycle; no separate Docker Compose stack is needed.

## License and sources

Our original packaging code is licensed under [AGPL-3.0-or-later](LICENSE). Upstream components retain their own licenses. See [NOTICE](NOTICE) and [SOURCES.md](SOURCES.md) for attribution, build instructions and version-traceability limitations.

## What is modified

The Dockerfiles extend the upstream `teslamate/teslamate` and `teslamate/grafana` images, install additional packages (including Nginx, jq and, where required, curl and privilege-switching utilities), and replace the image entrypoints with HA-specific startup wrappers. Nginx proxies requests and rewrites response URLs, redirects and cookie paths for ingress and optional direct access. The upstream application binaries and dashboards are inherited; the packaging, runtime and trust model are modified.

## Features

- Dedicated PostgreSQL 18 database with persistent storage and early startup.
- Modified downstream builds based on upstream application images, including inherited dashboards.
- Native Supervisor ingress and administrator-only sidebar panels.
- Optional direct HTTP access alongside ingress (TeslaMate port 4000, Grafana port 3000).
- Automatic MQTT broker discovery and authentication through Supervisor, with manual broker configuration also supported.
- Home Assistant MQTT device and entity discovery, enabled by default.
- Persistent database and Grafana storage included in Home Assistant app backups.

## Apps

| App | Documentation | Changelog |
| --- | --- | --- |
| Vehicle Logger | [Configuration](teslamate/DOCS.md) | [Changelog](teslamate/CHANGELOG.md) |
| Vehicle Logger Database | [Configuration and upgrades](postgres/DOCS.md) | [Changelog](postgres/CHANGELOG.md) |
| Vehicle Logger Dashboards | [Configuration](grafana/DOCS.md) | [Changelog](grafana/CHANGELOG.md) |

## Installation

Add this repository to Settings → Apps → App store → Repositories:

```text
https://github.com/danielszilagyi/vehicle-logger-ha-apps
```

1. Install Vehicle Logger Database, set a strong unique database password and start it.
2. Find its internal hostname on the app's Info page (typically a repository hash followed by the slug, with hyphens). Use that exact hostname in both other apps.
3. Start the Home Assistant Mosquitto app if using Supervisor-managed MQTT.
4. Install Vehicle Logger. Set the database hostname, password and a stable random encryption key (e.g. `openssl rand -hex 32`). Leave MQTT mode set to supervisor for HA Mosquitto. Start it.
5. Install Vehicle Logger Dashboards, configure the same database connection and a non-empty, unique Grafana admin password, then start it.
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

PostgreSQL is pinned to an explicit minor release within major version 18. A manual PostgreSQL 17 to 18 migration has been completed successfully on an existing installation.

Existing PostgreSQL 17 installations must follow the [major-version migration instructions](postgres/DOCS.md) before enabling the major-upgrade option. The old data directory is retained for safety. Remove it only after confirming the active data directory, validating the restored database and securing a fresh backup.

## Storage and backups

PostgreSQL and Grafana persist under their respective /data directories. Include all three apps in HA backups; also make regular logical PostgreSQL dumps and retain the TeslaMate encryption key securely. Stop database writers and the database itself before taking a consistent filesystem backup.

## Security and trust boundary

- The initialization wrapper starts as root inside the container to read Supervisor's protected options file and perform initialization. TeslaMate's upstream entrypoint and application run as the upstream `nonroot` user; Grafana runs as UID 472, not root.
- Nginx is started with a root master process and its workers drop privileges to the Nginx build's configured unprivileged user. The root wrapper and Nginx master remain privileged inside the container. This is not a fully rootless container, and differs from the original upstream runtime model.
- Ingress is intended for trusted Home Assistant administrators. Grafana ingress maps those administrators to a shared Grafana `admin` account with administrative privileges, including access to the configured PostgreSQL data source. The database role used by the apps has broad permissions, so this access can potentially permit reading or modifying sensitive vehicle data.
- TeslaMate has no independent web access authentication. With ingress, Home Assistant authentication is the access boundary; Tesla account authorization does not protect the web UI.
- If Home Assistant is accessible from the internet, the ingress applications are also remotely reachable by authenticated users with access to the panels. The apps do not provide an additional authentication layer for ingress. Prefer a trusted LAN or VPN; if remote access is necessary, secure Home Assistant with strong authentication, MFA and appropriate network or reverse-proxy access restrictions.
- Optional direct HTTP ports are disabled by default. Direct Grafana access requires its own login, while direct TeslaMate access is unauthenticated. Do not expose either direct port to the internet. Host port mappings are not LAN firewall rules.
- This deployment has a different trust model from the upstream installation guide and has not undergone an independent security audit.

## Project status

The apps are running on two independent HAOS installations, including a migrated production TeslaMate stack. PostgreSQL major-version migration, MQTT discovery and Grafana data migration have been exercised in real deployments.

This is an independently maintained deployment method, not an officially supported installation method of the TeslaMate project. TeslaMate and Grafana are pinned to upstream release `4.5.0`; upgrades require an explicit base-image tag change and app version bump. PostgreSQL is pinned to an explicit minor release within major version 18. The apps declare amd64 and aarch64 support, subject to upstream image availability. Not every architecture, upgrade path or backup/restore scenario has been tested.

## Dependency updates

Renovate groups stable releases of the two TeslaMate base images, increments both HA app patch versions, and synchronizes the release references in this README and SOURCES.md. Renovate tracks PostgreSQL 18 minor releases in separate PRs and increments the database app patch version. PostgreSQL major upgrades remain manual. CI checks the matching upstream versions, source references, upstream LICENSE and NOTICE, app version increments when runtime packaging changes, shell syntax, ShellCheck, Home Assistant app configuration linting and native amd64/aarch64 Docker builds.

Install the [Renovate GitHub App](https://github.com/apps/renovate) for this repository. Before enabling automatic patch updates, configure a GitHub branch ruleset for main requiring the **CI / validation** check (GitHub may display the check as **validation**), requiring pull requests and up-to-date branches, without a mandatory human approval or bot bypass. Disable force pushes and deletion. Enable repository auto-merge if desired. After the CI workflow has run successfully and the ruleset is active, set automerge to true in the TeslaMate patch-release rule and the PostgreSQL 18 minor-release rule as desired; Renovate will manage merging after tests pass. Minor and major updates remain manual. Verify the first generated Renovate PR before enabling automatic merging; native bumpVersions is experimental. The separate HAOS integration workflow runs on pull requests, daily and by manual dispatch, boots the current stable HAOS release under QEMU/KVM, and exercises actual Supervisor installation, startup, MQTT connection, HTTP access, authenticated ingress, rejection of forged Grafana authentication headers, PostgreSQL persistence, TeslaMate schema queries and dependency-ordered app restarts. It does not exercise vehicle authentication or database upgrade migrations. See [HAOS integration tests](tests/haos/README.md).

## Upstream attribution and support

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The application images are modified downstream container builds, not original upstream images. Upstream source: [TeslaMate](https://github.com/teslamate-org/teslamate). The upstream [license](https://github.com/teslamate-org/teslamate/blob/main/LICENSE), [NOTICE](https://github.com/teslamate-org/teslamate/blob/main/NOTICE) and [Trademark Policy](https://github.com/teslamate-org/teslamate/blob/main/TRADEMARK.md) apply as relevant; the upstream NOTICE is also reproduced in this repository. No trademark consent or upstream support is claimed. Report issues with this packaging to [this repository](https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues), not to the upstream maintainers. To obtain upstream support, reproduce the issue using an upstream-supported installation.
