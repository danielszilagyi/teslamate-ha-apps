# SPDX-License-Identifier: AGPL-3.0-or-later
FROM postgres:18.7-alpine
LABEL org.opencontainers.image.title="Vehicle Logger Database" \
      org.opencontainers.image.description="Unofficial modified HAOS packaging" \
      org.opencontainers.image.source="https://github.com/danielszilagyi/vehicle-logger-ha-apps" \
      org.opencontainers.image.documentation="https://github.com/danielszilagyi/vehicle-logger-ha-apps/blob/main/SOURCES.md"
RUN apk add --no-cache jq
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["/usr/local/bin/ha-run"]
CMD ["postgres"]
