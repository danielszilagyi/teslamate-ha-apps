# Vehicle Logger Dashboards — unofficial app

**This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.**

This is a modified downstream container built from the upstream dashboard image. The startup wrapper runs as root for configuration and directory ownership, then launches Grafana as UID 472. Nginx rewrites responses for ingress and direct access; its master starts as root and workers drop privileges. This container is not fully rootless.

**Before installing:** Authorized Home Assistant administrators using ingress are mapped to the same Grafana admin account, with full Grafana administration and access to the configured PostgreSQL data source. The database role has broad permissions and can potentially be used to read or modify vehicle data. There is no separate Grafana login through ingress. If Home Assistant is reachable from the Internet, the ingress panel is remotely reachable too. Prefer a trusted network or VPN, and protect remote HA access with MFA and appropriate access controls. Optional port 3000 requires a Grafana login and is disabled by default; never forward it to the Internet.

## Upstream attribution and support

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The application images are modified downstream container builds, not original upstream images. Upstream source: [TeslaMate](https://github.com/teslamate-org/teslamate). The upstream [license](https://github.com/teslamate-org/teslamate/blob/main/LICENSE), [NOTICE](https://github.com/teslamate-org/teslamate/blob/main/NOTICE) and [Trademark Policy](https://github.com/teslamate-org/teslamate/blob/main/TRADEMARK.md) apply as relevant; the upstream NOTICE is also reproduced in this repository. No trademark consent or upstream support is claimed. Report issues with this packaging to [this repository](https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues), not to the upstream maintainers. To obtain upstream support, reproduce the issue using an upstream-supported installation.
