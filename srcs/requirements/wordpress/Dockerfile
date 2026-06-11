FROM debian:bullseye

RUN apt-get update && apt-get install -y \
    php7.4-fpm \
    php7.4-mysql \
    php7.4-curl \
    php7.4-gd \
    php7.4-mbstring \
    php7.4-xml \
    php7.4-zip \
    php7.4-redis \
    curl \
    mariadb-client \
    dumb-init \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /run/php /var/www/html

# Install wp-cli
RUN curl -O https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    && chmod +x wp-cli.phar \
    && mv wp-cli.phar /usr/local/bin/wp

COPY conf/ /etc/php/7.4/fpm/pool.d/
COPY tools/ /docker-entrypoint.d/

RUN chmod +x /docker-entrypoint.d/*.sh \
    && chown -R www-data:www-data /var/www/html /run/php

EXPOSE 9000

# Healthcheck using php-fpm status or simple tcp
HEALTHCHECK --interval=10s --timeout=5s --retries=5 \
  CMD curl -f http://127.0.0.1:9000/status || exit 1

ENTRYPOINT ["/usr/bin/dumb-init", "--"]
CMD ["/docker-entrypoint.d/setup.sh"]
