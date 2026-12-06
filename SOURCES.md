# Sources and licensing

This project is an unofficial community tool and is not affiliated with, endorsed by, or supported by the official TeslaMate project.

The original packaging code is licensed under AGPL-3.0-or-later (see LICENSE). Upstream components retain their own licenses and copyright notices. The upstream NOTICE is preserved verbatim.

## Source and modifications

Packaging: https://github.com/danielszilagyi/vehicle-logger-ha-apps

The repository publishes Dockerfiles, startup scripts, Supervisor configuration and Nginx configuration. Changes comprise HA-specific packaging, additional OS packages, startup wrappers, privilege switching, MQTT configuration and reverse proxy integration. No upstream application source patches are maintained here. Modification dates and history are recorded in Git and the app changelogs.

| Base image | Source |
| --- | --- |
| teslamate/teslamate:4.5.0 | https://github.com/teslamate-org/teslamate/tree/v4.5.0 |
| teslamate/grafana:4.5.0 | https://github.com/teslamate-org/teslamate/tree/v4.5.0 and https://github.com/grafana/grafana |
| postgres:18.7-alpine | https://github.com/docker-library/postgres and https://github.com/postgres/postgres |

Pinned upstream release: https://github.com/teslamate-org/teslamate/releases/tag/v4.5.0

Upstream license: https://github.com/teslamate-org/teslamate/blob/v4.5.0/LICENSE

Upstream NOTICE: https://github.com/teslamate-org/teslamate/blob/v4.5.0/NOTICE

Upstream trademark policy: https://github.com/teslamate-org/teslamate/blob/v4.5.0/TRADEMARK.md

Nginx source: https://github.com/nginx/nginx

Additional packages and their sources are available through the base distribution repositories (https://pkgs.alpinelinux.org/ and https://packages.debian.org/). Their individual licenses apply.

## Building and identifying versions

Supervisor builds the images locally from the individual app directories. This repository publishes build recipes, not prebuilt modified images.

From a checked-out revision:

```sh
docker build --pull -t vehicle-logger:local ./teslamate
docker build --pull -t vehicle-logger-grafana:local ./grafana
docker build --pull -t vehicle-logger-postgres:local ./postgres
```

Normal operation also requires Supervisor configuration. TeslaMate and its dashboard image are pinned to release 4.5.0. PostgreSQL is pinned to an explicit minor release within major version 18. Image tags can be republished, and dependency repositories may change; a release tag is not an immutable digest. Record the packaging Git commit, actual base-image digest and upstream release or source revision at build time. For example, inspect each freshly pulled base image before building:

```sh
git rev-parse HEAD
for image in teslamate/teslamate:4.5.0 teslamate/grafana:4.5.0 postgres:18.7-alpine; do
  docker pull "$image"
  docker image inspect "$image" --format '{{json .RepoDigests}} {{json .Config.Labels}}'
done
```

For exact base-image reproduction, use those recorded digests in the FROM instructions and locate corresponding upstream releases or source commits. A later pull of a tag cannot establish the base image of an earlier build. Package repositories can also change. The OCI labels identify the packaging repository, not a verified upstream revision. Preserve existing upstream legal notices. Source questions: https://github.com/danielszilagyi/vehicle-logger-ha-apps/issues.
