FROM debian:bullseye

RUN apt-get update && apt-get install -y \
    mariadb-server \
    mariadb-client \
    dumb-init \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /run/mysqld /var/lib/mysql \
    && chown -R mysql:mysql /run/mysqld /var/lib/mysql

COPY conf/ /etc/mysql/mariadb.conf.d/
COPY tools/ /docker-entrypoint-initdb.d/

RUN chmod +x /docker-entrypoint-initdb.d/*.sh

EXPOSE 3306

VOLUME ["/var/lib/mysql"]

HEALTHCHECK --interval=10s --timeout=5s --retries=5 \
  CMD mysqladmin ping -h 127.0.0.1 --silent || exit 1

ENTRYPOINT ["/usr/bin/dumb-init", "--"]
CMD ["mysqld", "--user=mysql", "--console"]
