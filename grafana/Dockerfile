FROM teslamate/grafana:latest
USER root
# The upstream Grafana image is Alpine-based.
RUN apk add --no-cache jq su-exec netcat-openbsd nginx
COPY nginx.conf /etc/teslamate-nginx.conf
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["/usr/local/bin/ha-run"]
