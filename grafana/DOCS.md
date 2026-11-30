Set the same database hostname and password as TeslaMate. Set a strong Grafana admin password before first start. The upstream TeslaMate dashboards and provisioning are inherited from the image. Grafana data persists in /data/grafana. Changing the initial admin password option does not reset an existing Grafana account.

## Ingress

Open Web UI from the app page or enable Show in sidebar. Only HA administrators can access the panel; they share the existing Grafana admin account through the trusted ingress proxy. No separate Grafana login is required. Port 3000 is disabled by default. Existing Grafana storage is retained. The ingress proxy translates generated URLs using Supervisor's X-Ingress-Path header. If the Grafana admin account was renamed or removed, restore the username admin before upgrading.

## Optional direct LAN access

In the app Configuration → Network section, enter 3000 for 3000/tcp to publish the direct HTTP listener. Leave it empty to disable direct access. Restart the app after changing the mapping. Ingress and sidebar access remain available regardless of this mapping. Browse to http://<HA-LAN-IP>:3000/. Direct connections require the existing Grafana login; only the Supervisor listener injects admin authentication. Do not forward this port on your router or expose it to the Internet. Host port mappings are not LAN firewall rules.
