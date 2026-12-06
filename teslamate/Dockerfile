# SPDX-License-Identifier: AGPL-3.0-or-later
FROM teslamate/teslamate:4.5.0
LABEL org.opencontainers.image.title="Vehicle Logger" \
      org.opencontainers.image.description="Unofficial modified HAOS packaging" \
      org.opencontainers.image.source="https://github.com/danielszilagyi/vehicle-logger-ha-apps" \
      org.opencontainers.image.documentation="https://github.com/danielszilagyi/vehicle-logger-ha-apps/blob/main/SOURCES.md"
USER root
# The upstream TeslaMate image is Debian-based.
RUN apt-get update \
    && apt-get install -y --no-install-recommends jq curl gosu nginx \
    && rm -rf /var/lib/apt/lists/*
COPY nginx.conf /etc/teslamate-nginx.conf
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["tini", "--", "/usr/local/bin/ha-run"]
CMD ["bin/teslamate", "start"]
