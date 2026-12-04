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

Open Web UI or enable Show in sidebar to open TeslaMate through Home Assistant. The panel is restricted to HA administrators. Enter the Tesla API tokens in TeslaMate's own authentication page; Home Assistant ingress does not replace Tesla account authorization. Port 4000 is disabled by default. The proxy translates TeslaMate's generated URL prefix separately for ingress and direct access. The reverse proxy supports LiveView WebSocket upgrades.

## Optional direct LAN access

In the app Configuration → Network section, enter 4000 for 4000/tcp to publish the direct HTTP listener. Leave it empty to disable direct access. Restart the app after changing the mapping. Ingress and sidebar access remain available regardless of this mapping. Browse to http://<HA-LAN-IP>:4000/. TeslaMate does not provide web access authentication. Anyone who can reach the direct port can use the UI; enable only on a trusted network. Do not forward this port on your router or expose it to the Internet. Host port mappings are not LAN firewall rules.
