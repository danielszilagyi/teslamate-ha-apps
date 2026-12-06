# SPDX-License-Identifier: AGPL-3.0-or-later
FROM teslamate/grafana:4.5.0
LABEL org.opencontainers.image.title="Vehicle Logger Dashboards" \
      org.opencontainers.image.description="Unofficial modified HAOS packaging" \
      org.opencontainers.image.source="https://github.com/danielszilagyi/vehicle-logger-ha-apps" \
      org.opencontainers.image.documentation="https://github.com/danielszilagyi/vehicle-logger-ha-apps/blob/main/SOURCES.md"
USER root
# The upstream Grafana image is Alpine-based.
RUN apk add --no-cache jq su-exec netcat-openbsd nginx
COPY nginx.conf /etc/teslamate-nginx.conf
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["/usr/local/bin/ha-run"]
