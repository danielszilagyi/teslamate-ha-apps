# Changelog

## 0.1.7
- Remove redundant Supervisor defaults from the app configuration; behavior is unchanged.
- Mark the database readiness retry loop variable as intentionally unused.

## 0.1.6
- Set startup script permissions directly when copying it into the image.

## 0.1.5
- Pin the upstream Grafana dashboard image to TeslaMate release 4.5.0.
- Simplify package installation and privilege switching for the upstream Alpine image.

## 0.1.4
- Handle intentional shutdown signals with a successful exit status so Supervisor does not report a normal stop as an error.
- Wait for Grafana and Nginx to exit during cleanup; retain failure status for unexpected process exits.

## 0.1.3
- Fix session cookie path rewriting for direct access and ingress, including paths without a trailing slash.
- Add startup diagnostics and explicit errors for missing required configuration.
- Retain the lightweight TCP database readiness check.

## 0.1.2
- Add optional direct HTTP access on port 3000 alongside Supervisor ingress.
- Require Grafana authentication for direct access while retaining trusted proxy authentication for ingress.
- Keep direct port publishing disabled by default.

## 0.1.1
- Add Supervisor ingress and an administrator-only sidebar panel.
- Add trusted proxy authentication and WebSocket support.

## 0.1.0
- Initial Home Assistant app packaging using the upstream TeslaMate Grafana image.
- Persist Grafana data and plugins under /data/grafana.
- Wait for database connectivity before startup.
