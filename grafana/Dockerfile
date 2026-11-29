FROM teslamate/grafana:latest
USER root
RUN if command -v apk >/dev/null; then apk add --no-cache jq su-exec netcat-openbsd nginx curl; else apt-get update && apt-get install -y --no-install-recommends jq gosu netcat-openbsd nginx curl && rm -rf /var/lib/apt/lists/*; fi
COPY nginx.conf /etc/teslamate-nginx.conf
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["/usr/local/bin/ha-run"]
