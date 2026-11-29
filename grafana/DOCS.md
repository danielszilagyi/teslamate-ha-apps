Set the same database hostname and password as TeslaMate. Set a strong Grafana admin password before first start. The upstream TeslaMate dashboards and provisioning are inherited from the image. Grafana data persists in /data/grafana. Changing the initial admin password option does not reset an existing Grafana account.

## Ingress

Open Web UI from the app page or enable Show in sidebar. Only HA administrators can access the panel; they share the existing Grafana admin account through the trusted ingress proxy. No separate Grafana login is required. Port 3000 is no longer published. Existing Grafana storage is retained. The ingress path is discovered from Supervisor at startup. If the Grafana admin account was renamed or removed, restore the username admin before upgrading.
