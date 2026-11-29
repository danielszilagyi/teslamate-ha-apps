FROM teslamate/teslamate:latest
USER root
RUN if command -v apk >/dev/null; then apk add --no-cache jq netcat-openbsd; else apt-get update && apt-get install -y --no-install-recommends jq netcat-openbsd && rm -rf /var/lib/apt/lists/*; fi
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
USER 1000
ENTRYPOINT ["/usr/local/bin/ha-run"]
CMD ["/opt/app/bin/teslamate", "start"]
