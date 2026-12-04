# TeslaMate Home Assistant Apps

Experimental, unofficial HAOS packaging of TeslaMate, PostgreSQL and TeslaMate Grafana. No Docker Compose required.

## Installation

Add https://github.com/danielszilagyi/teslamate-ha-apps to Settings → Apps → App store → Repositories.

1. Install TeslaMate PostgreSQL, set a strong unique database password and start it.
2. Find its internal hostname on the app's Info page (typically a repository hash followed by the slug, with hyphens). Use that exact hostname in both other apps.
3. Install TeslaMate. Set the database password, hostname, a stable random encryption key (e.g. `openssl rand -hex 32`), and leave MQTT mode set to supervisor for HA Mosquitto. Start it.
4. Install TeslaMate Grafana, configure the same database connection and a unique Grafana admin password, then start it.
5. Open TeslaMate and Grafana through their respective Open Web UI or Show in sidebar controls. Sign in to TeslaMate using its upstream authentication flow. Grafana ingress uses the existing admin account and is restricted to HA administrators.

By default TeslaMate discovers MQTT credentials through Supervisor. Start the HA Mosquitto app first. For external MQTT select manual mode and configure the connection. MQTT can also be disabled.

## Storage and security

PostgreSQL and Grafana persist under their respective /data directories. Include all three apps in HA backups; also make regular logical PostgreSQL dumps and retain the TeslaMate encryption key securely. Stop writers before taking a consistent filesystem backup. TeslaMate and Grafana use ingress by default. Both panels are restricted to HA administrators. Optional direct HTTP ports 4000 and 3000 can be enabled independently in each app's Configuration → Network section; ingress remains enabled. Direct Grafana access requires its own login. Direct TeslaMate access is unauthenticated; restrict it to trusted networks. Do not forward either port to the Internet. TeslaMate itself is not an access-control boundary.

This initial implementation is untested on HAOS. Upstream application images currently use rolling latest tags; PostgreSQL is pinned to major 18. Existing PostgreSQL 17 installations must follow the manual migration instructions in postgres/DOCS.md before enabling the major-upgrade option. Before production use, pin tested image versions and validate upgrades, backups and restores. Supported architectures are intended to be amd64 and aarch64, subject to upstream image availability. Rebuilding an app may pull a newer upstream image.
