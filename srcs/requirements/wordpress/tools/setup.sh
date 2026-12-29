#!/bin/sh
set -e

WP_DIR=/var/www/html
DOMAIN=${DOMAIN_NAME:-localhost}
SQL_DATABASE=${SQL_DATABASE:-wordpress_db}
SQL_USER=${SQL_USER:-wp_user}
SQL_HOST=${SQL_HOST:-mariadb}
MARIADB_PORT=${MARIADB_PORT:-3306}

# Build DB host with port (WordPress supports host:port format)
DB_HOST="$SQL_HOST"
if [ "$MARIADB_PORT" != "3306" ]; then
    DB_HOST="$SQL_HOST:$MARIADB_PORT"
fi

# Build site URL (the port is only part of it when it is not the HTTPS default)
SITE_URL="https://$DOMAIN"
if [ "${NGINX_PORT:-443}" != "443" ]; then
    SITE_URL="$SITE_URL:$NGINX_PORT"
fi

# Read secrets
DB_PASS=$(cat /run/secrets/db_password)
WP_ADMIN_PASS=$(cat /run/secrets/credentials)
WP_USER_PASS=$(cat /run/secrets/wp_user_password)

echo "[WordPress] Setting up..."

# Ensure correct ownership
chown -R www-data:www-data "$WP_DIR"

# Download WordPress if not present
if [ ! -f "$WP_DIR/wp-includes/version.php" ]; then
    echo "[WordPress] Downloading WordPress core..."
    wp core download --path="$WP_DIR" --allow-root
fi

# Create wp-config.php if not present
if [ ! -f "$WP_DIR/wp-config.php" ]; then
    echo "[WordPress] Creating wp-config.php..."
    wp config create \
        --path="$WP_DIR" \
        --dbname="$SQL_DATABASE" \
        --dbuser="$SQL_USER" \
        --dbpass="$DB_PASS" \
        --dbhost="$DB_HOST" \
        --dbcharset="utf8mb4" \
        --skip-check \
        --allow-root
fi

# Update DB_HOST in wp-config.php if it already exists
if [ -f "$WP_DIR/wp-config.php" ]; then
    sed -i "s/define( *'DB_HOST'.*/define( 'DB_HOST', '$DB_HOST' );/" "$WP_DIR/wp-config.php"
fi

# Wait for MariaDB to be ready
echo "[WordPress] Waiting for MariaDB..."
for i in $(seq 1 60); do
    if wp db check --path="$WP_DIR" --allow-root > /dev/null 2>&1; then
        echo "[WordPress] Database connection established."
        break
    fi
    if [ "$i" -eq 60 ]; then
        echo "[WordPress] ERROR: Could not connect to database after 60 attempts."
        exit 1
    fi
    sleep 2
done

# Install WordPress if not already installed
if ! wp core is-installed --path="$WP_DIR" --allow-root 2>/dev/null; then
    echo "[WordPress] Installing WordPress..."
    wp core install \
        --path="$WP_DIR" \
        --url="$SITE_URL" \
        --title="${WP_TITLE:-Inception}" \
        --admin_user="${WP_ADMIN_USER:-wp_boss}" \
        --admin_password="$WP_ADMIN_PASS" \
        --admin_email="${WP_ADMIN_EMAIL:-admin@$DOMAIN}" \
        --skip-email \
        --allow-root

    # Create secondary user
    echo "[WordPress] Creating secondary user..."
    wp user create \
        "${WP_USER:-wp_author}" \
        "${WP_USER_EMAIL:-author@$DOMAIN}" \
        --role=author \
        --user_pass="$WP_USER_PASS" \
        --path="$WP_DIR" \
        --allow-root

    # Update site description
    wp option update blogdescription "Born to code - 42 Inception" \
        --path="$WP_DIR" \
        --allow-root

    echo "[WordPress] Installation complete!"
else
    echo "[WordPress] WordPress is already installed."
fi

# Keep the site URL in line with srcs/.env (the port may have been changed)
wp option update home "$SITE_URL" --path="$WP_DIR" --allow-root
wp option update siteurl "$SITE_URL" --path="$WP_DIR" --allow-root

# PHP-FPM port
FPM_PORT=${PHP_FPM_PORT:-9000}
sed -i "s/listen = 9000/listen = $FPM_PORT/g" /etc/php/8.2/fpm/pool.d/www.conf

# Set correct permissions
find "$WP_DIR" -type d -exec chmod 755 {} \; 2>/dev/null || true
find "$WP_DIR" -type f -exec chmod 644 {} \; 2>/dev/null || true
chown -R www-data:www-data "$WP_DIR" 2>/dev/null || true

# Ensure PHP run directory exists
mkdir -p /run/php

echo "[WordPress] Starting php-fpm..."
exec php-fpm8.2 -F
