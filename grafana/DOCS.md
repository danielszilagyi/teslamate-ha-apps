# Vehicle Logger Dashboards — unofficial app

**This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.**

This is a modified downstream container built from the upstream dashboard image. The startup wrapper runs as root for configuration and directory ownership, then launches Grafana as UID 472. Nginx rewrites responses for ingress and direct access; its master starts as root and workers drop privileges. This container is not fully rootless.

**Before installing:** Authorized Home Assistant administrators using ingress are mapped to the same Grafana admin account, with full Grafana administration and access to the configured PostgreSQL data source. The database role has broad permissions and can potentially be used to read or modify vehicle data. There is no separate Grafana login through ingress. If Home Assistant is reachable from the Internet, the ingress panel is remotely reachable too. Prefer a trusted network or VPN, and protect remote HA access with MFA and appropriate access controls. Optional port 3000 requires a Grafana login and is disabled by default; never forward it to the Internet.

Set the same database hostname and password as TeslaMate. Set a strong Grafana admin password before first start. The upstream TeslaMate dashboards and provisioning are inherited from the image. Grafana data persists in /data/grafana. Changing the initial admin password option does not reset an existing Grafana account.

## Ingress

Open Web UI from the app page or enable Show in sidebar. Only HA administrators can access the panel; they share the existing Grafana admin account through the trusted ingress proxy. No separate Grafana login is required. Port 3000 is disabled by default. Existing Grafana storage is retained. The ingress proxy translates generated URLs using Supervisor's X-Ingress-Path header. If the Grafana admin account was renamed or removed, restore the username admin before upgrading.

## Optional direct LAN access

In the app Configuration → Network section, enter 3000 for 3000/tcp to publish the direct HTTP listener. Leave it empty to disable direct access. Restart the app after changing the mapping. Ingress and sidebar access remain available regardless of this mapping. Browse to http://<HA-LAN-IP>:3000/. Direct connections require the existing Grafana login; only the Supervisor listener injects admin authentication. Do not forward this port on your router or expose it to the Internet. Host port mappings are not LAN firewall rules.

## Upstream attribution and support

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The application images are modified downstream container builds, not original upstream images. Upstream source: [TeslaMate](https://github.com/teslamate-org/teslamate). The upstream [license](https://github.com/teslamate-org/teslamate/blob/main/LICENSE), [NOTICE](https://github.com/teslamate-org/teslamate/blob/main/NOTICE) and [Trademark Policy](https://github.com/teslamate-org/teslamate/blob/main/TRADEMARK.md) apply as relevant; the upstream NOTICE is also reproduced in this repository. No trademark consent or upstream support is claimed. Report issues with this packaging to [this repository](https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues), not to the upstream maintainers. To obtain upstream support, reproduce the issue using an upstream-supported installation.
