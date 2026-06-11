FROM debian:bullseye

RUN apt-get update && apt-get install -y \
    nginx \
    openssl \
    dumb-init \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /etc/nginx/ssl /var/www/html

COPY conf/ /etc/nginx/conf.d/
COPY tools/ /docker-entrypoint.d/

RUN chmod +x /docker-entrypoint.d/*.sh

EXPOSE 443

HEALTHCHECK --interval=15s --timeout=5s --retries=5 \
  CMD echo -n | openssl s_client -connect 127.0.0.1:443 -servername localhost 2>/dev/null | grep -q "SSL handshake" || exit 1

ENTRYPOINT ["/usr/bin/dumb-init", "--"]
CMD ["/docker-entrypoint.d/entrypoint.sh"]
