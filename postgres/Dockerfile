FROM postgres:17-alpine
RUN apk add --no-cache jq
COPY run.sh /usr/local/bin/ha-run
RUN chmod 755 /usr/local/bin/ha-run
ENTRYPOINT ["/usr/local/bin/ha-run"]
CMD ["postgres"]
