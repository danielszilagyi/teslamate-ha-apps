# Changelog

## 0.1.9
- Remove redundant Supervisor defaults from the app configuration; behavior is unchanged.

## 0.1.8
- Set startup script permissions directly when copying it into the image.
- Wait for TeslaMate and Nginx to exit on shutdown.

## 0.1.7
- Discover the actual Supervisor ingress path before starting Phoenix, so LiveView join URLs match its configured route prefix.
- Remove artificial-prefix response and cookie rewriting from the logger proxy.
- Preserve direct LAN access via a redirect to the canonical ingress path on the same host and port. This exposes the ingress identifier to direct-access clients; keep the optional port disabled unless the LAN is trusted.
- Validate the generated Nginx configuration before startup.


## 0.1.6
- Pin the upstream TeslaMate image to TeslaMate release 4.5.0.
- Simplify package installation and privilege switching for the upstream Debian image.

## 0.1.5
- Redirect requests containing the internal URL prefix to the correct public path when they reach the app proxy, avoiding 404s after LiveView full-page navigation.
- Correct cookie path rewriting for paths with or without a trailing slash.
- LiveView WebSocket navigation messages themselves are not rewritten; ingress navigation outside the ingress prefix remains a limitation.

## 0.1.4
- Enable Home Assistant MQTT discovery by default.
- Add configurable discovery prefix and optional TeslaMate URL.
- Support discovery with both Supervisor-managed and manual MQTT connections.

## 0.1.3
- Add optional direct HTTP access on port 4000 alongside Supervisor ingress.
- Keep direct port publishing disabled by default.
- Separate ingress and direct URL rewriting.

## 0.1.2
- Add Supervisor ingress and an administrator-only sidebar panel.
- Add reverse proxy support for the TeslaMate UI and LiveView WebSockets.

## 0.1.1
- Fix access to the protected app configuration file during startup.
- Drop privileges before running the upstream TeslaMate entrypoint.
- Add automatic MQTT connection settings and credentials through Supervisor.
- Retain manual MQTT configuration and the option to disable MQTT.

## 0.1.0
- Initial Home Assistant app packaging using the upstream TeslaMate image.
- Add database, encryption key and MQTT configuration.
