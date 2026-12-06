# Vehicle Logger — unofficial app

**This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.**

This is a modified downstream container built from the upstream application image. The custom startup wrapper reads Supervisor configuration as root, obtains MQTT credentials if configured, and drops privileges to the upstream nonroot user before executing the upstream entrypoint. Nginx proxies ingress and direct access using a common canonical URL path; its master starts as root and workers drop privileges. This container is not fully rootless.

**Before installing:** Home Assistant ingress is the web authentication boundary. Anyone with authorized access to the ingress panel can access the application UI; the Tesla account token flow is not web access authentication. If Home Assistant is remotely accessible, the app is remotely accessible through ingress too. Direct port 4000 is optional, disabled by default, and has no web authentication. Use a trusted network or VPN and protect remote HA access with MFA and appropriate access controls. Never forward port 4000 to the Internet. Enabling direct access exposes the ingress identifier in LAN browser URLs, history and potentially referrers; keep the port disabled if this is unacceptable. The identifier does not replace HA ingress session authentication.

Set the database hostname and password from the PostgreSQL app. Generate a strong encryption key once and retain it across reinstalls and restores.

## MQTT

The default mqtt_mode is supervisor. Start the Home Assistant Mosquitto app before TeslaMate. Supervisor supplies the broker connection settings and credentials; no manual MQTT user is needed. The manual MQTT fields are ignored in supervisor mode.

For an external broker, set mqtt_mode to manual and supply the hostname, port and credentials. To disable MQTT, set mqtt_enabled to false.

Existing installations with manually configured MQTT should select manual mode to retain those settings.

## Home Assistant MQTT discovery

Discovery is enabled by default when MQTT is enabled. Set `mqtt_home_assistant_discovery` to false to opt out. The default discovery prefix is `homeassistant`; change `mqtt_home_assistant_discovery_prefix` if your HA MQTT integration uses a different prefix. Optionally set `mqtt_home_assistant_discovery_url` to the TeslaMate web URL (for example `http://192.168.1.100:4000/`, with direct access enabled). Leave it empty to omit the URL. Discovery works in both Supervisor and manual MQTT modes.

## Startup

The initialization wrapper reads the protected options file as root and then drops privileges to the upstream nonroot user. The upstream entrypoint waits for PostgreSQL and applies database migrations. The web UI is available through Supervisor ingress.

## Ingress

Open Web UI or enable Show in sidebar to open TeslaMate through Home Assistant. The panel is restricted to HA administrators. Enter the Tesla API tokens in TeslaMate's own authentication page; Home Assistant ingress does not replace Tesla account authorization. Port 4000 is disabled by default. The startup wrapper retrieves its canonical ingress path from Supervisor and configures Phoenix with it. Supervisor strips the ingress prefix before forwarding requests; the reverse proxy supports LiveView WebSocket upgrades without rewriting response bodies. Restart the app if Supervisor changes the ingress identifier.

## Optional direct LAN access

In the app Configuration → Network section, enter 4000 for 4000/tcp to publish the direct HTTP listener. Leave it empty to disable direct access. Restart the app after changing the mapping. Ingress and sidebar access remain available regardless of this mapping. Browse to http://<HA-LAN-IP>:4000/. Direct access redirects to the canonical ingress path on the same LAN host and port. TeslaMate does not provide web access authentication. Anyone who can reach the direct port can use the UI; enable only on a trusted network. Do not forward this port on your router or expose it to the Internet. Host port mappings are not LAN firewall rules.

## Upstream attribution and support

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The application images are modified downstream container builds, not original upstream images. Upstream source: [TeslaMate](https://github.com/teslamate-org/teslamate). The upstream [license](https://github.com/teslamate-org/teslamate/blob/main/LICENSE), [NOTICE](https://github.com/teslamate-org/teslamate/blob/main/NOTICE) and [Trademark Policy](https://github.com/teslamate-org/teslamate/blob/main/TRADEMARK.md) apply as relevant; the upstream NOTICE is also reproduced in this repository. No trademark consent or upstream support is claimed. Report issues with this packaging to [this repository](https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues), not to the upstream maintainers. To obtain upstream support, reproduce the issue using an upstream-supported installation.
