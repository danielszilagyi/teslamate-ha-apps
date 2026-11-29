FROM teslamate/teslamate:latest
USER root
RUN if command -v apk >/dev/null; then apk add --no-cache jq curl su-exec nginx; else apt-get update && apt-get install -y --no-install-recommends jq curl gosu nginx && rm -rf /var/lib/apt/lists/*; fi
COPY nginx.conf /etc/teslamate-nginx.conf
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["tini", "--", "/usr/local/bin/ha-run"]
CMD ["bin/teslamate", "start"]
