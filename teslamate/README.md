# Vehicle Logger — unofficial app

**This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.**

This is a modified downstream container built from the upstream application image. The custom startup wrapper reads Supervisor configuration as root, obtains MQTT credentials if configured, and drops privileges to the upstream nonroot user before executing the upstream entrypoint. Nginx proxies ingress and direct access using a common canonical URL path; its master starts as root and workers drop privileges. This container is not fully rootless.

**Before installing:** Home Assistant ingress is the web authentication boundary. Anyone with authorized access to the ingress panel can access the application UI; the Tesla account token flow is not web access authentication. If Home Assistant is remotely accessible, the app is remotely accessible through ingress too. Direct port 4000 is optional, disabled by default, and has no web authentication. Use a trusted network or VPN and protect remote HA access with MFA and appropriate access controls. Never forward port 4000 to the Internet. Enabling direct access exposes the ingress identifier in LAN browser URLs, history and potentially referrers; keep the port disabled if this is unacceptable. The identifier does not replace HA ingress session authentication.

## Upstream attribution and support

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The application images are modified downstream container builds, not original upstream images. Upstream source: [TeslaMate](https://github.com/teslamate-org/teslamate). The upstream [license](https://github.com/teslamate-org/teslamate/blob/main/LICENSE), [NOTICE](https://github.com/teslamate-org/teslamate/blob/main/NOTICE) and [Trademark Policy](https://github.com/teslamate-org/teslamate/blob/main/TRADEMARK.md) apply as relevant; the upstream NOTICE is also reproduced in this repository. No trademark consent or upstream support is claimed. Report issues with this packaging to [this repository](https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues), not to the upstream maintainers. To obtain upstream support, reproduce the issue using an upstream-supported installation.
