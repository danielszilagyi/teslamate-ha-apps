Set the database hostname and password from the PostgreSQL app. Generate a strong encryption key once and retain it across reinstalls and restores.

## MQTT

The default mqtt_mode is supervisor. Start the Home Assistant Mosquitto app before TeslaMate. Supervisor supplies the broker connection settings and credentials; no manual MQTT user is needed. The manual MQTT fields are ignored in supervisor mode.

For an external broker, set mqtt_mode to manual and supply the hostname, port and credentials. To disable MQTT, set mqtt_enabled to false.

Existing installations with manually configured MQTT should select manual mode to retain those settings.

## Startup

The initialization wrapper reads the protected options file as root and then drops privileges to the upstream nonroot user. The upstream entrypoint waits for PostgreSQL and applies database migrations. The web UI is available through Supervisor ingress.

## Ingress

Open Web UI or enable Show in sidebar to open TeslaMate through Home Assistant. The panel is restricted to HA administrators. Enter the Tesla API tokens in TeslaMate's own authentication page; Home Assistant ingress does not replace Tesla account authorization. Port 4000 is loopback-only and no longer published. The ingress prefix is discovered at startup and passed to TeslaMate using URL_PATH. The reverse proxy supports LiveView WebSocket upgrades.
