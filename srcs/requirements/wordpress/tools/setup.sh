#!/bin/sh
set -e

# WordPress container entrypoint / setup script
# - Downloads WordPress if missing
# - Generates wp-config.php using env + secrets
# - Installs WP core + creates admin + secondary user
# - Then starts php-fpm

WP_DIR=/var/www/html
DOMAIN=${DOMAIN_NAME:-localhost}
SQL_DATABASE=${SQL_DATABASE:-wordpress_db}
SQL_USER=${SQL_USER:-wp_db_user}
SQL_HOST=${SQL_HOST:-mariadb}

# Read secrets if mounted (Docker secrets or volume)
if [ -f /run/secrets/db_password ]; then
  DB_PASS=$(cat /run/secrets/db_password)
elif [ -n "$SQL_PASSWORD" ]; then
  DB_PASS=$SQL_PASSWORD
else
  DB_PASS=wpuserpass
fi

if [ -f /run/secrets/wp_admin_password ]; then
  WP_ADMIN_PASS=$(cat /run/secrets/wp_admin_password)
elif [ -n "$WP_ADMIN_PASSWORD" ]; then
  WP_ADMIN_PASS=$WP_ADMIN_PASSWORD
else
  WP_ADMIN_PASS=adminpass
fi

if [ -f /run/secrets/wp_user_password ]; then
  WP_USER_PASS=$(cat /run/secrets/wp_user_password)
elif [ -n "$WP_USER_PASSWORD" ]; then
  WP_USER_PASS=$WP_USER_PASSWORD
else
  WP_USER_PASS=userpass
fi

echo "[wordpress] Ensuring ownership..."
chown -R www-data:www-data "$WP_DIR"

if [ ! -f "$WP_DIR/wp-config.php" ]; then
  echo "[wordpress] Downloading WordPress..."
  wp core download --path="$WP_DIR" --allow-root

  echo "[wordpress] Creating wp-config.php..."
  wp config create \
    --path="$WP_DIR" \
    --dbname="$SQL_DATABASE" \
    --dbuser="$SQL_USER" \
    --dbpass="$DB_PASS" \
    --dbhost="$SQL_HOST" \
    --dbcharset="utf8mb4" \
    --allow-root

  echo "[wordpress] Installing WordPress core..."
  wp core install \
    --path="$WP_DIR" \
    --url="https://$DOMAIN" \
    --title="${WP_TITLE:-Inception}" \
    --admin_user="${WP_ADMIN_USER:-wp_supervisor}" \
    --admin_password="$WP_ADMIN_PASS" \
    --admin_email="${WP_ADMIN_EMAIL:-admin@$DOMAIN}" \
    --skip-email \
    --allow-root

  if [ -n "${WP_USER}" ]; then
    echo "[wordpress] Creating secondary user ${WP_USER}..."
    wp user create \
      "${WP_USER}" \
      "${WP_USER_EMAIL:-user@$DOMAIN}" \
      --role=author \
      --user_pass="$WP_USER_PASS" \
      --allow-root \
      --path="$WP_DIR" || true
  fi

  echo "[wordpress] Basic hardening and settings..."
  wp option update blogdescription "Born to code - 42 Inception" --allow-root --path="$WP_DIR" || true

  # Set correct file permissions
  find "$WP_DIR" -type d -exec chmod 755 {} \;
  find "$WP_DIR" -type f -exec chmod 644 {} \;
  chown -R www-data:www-data "$WP_DIR"
else
  echo "[wordpress] wp-config.php exists, skipping fresh install."
fi

echo "[wordpress] Starting php-fpm..."
mkdir -p /run/php
exec php-fpm7.4 -F
