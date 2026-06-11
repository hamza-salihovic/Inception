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

# Ensure wp-config.php exists first (with --skip-check to survive slow grants)
if [ ! -f "$WP_DIR/wp-config.php" ]; then
  if [ ! -f "$WP_DIR/wp-config-sample.php" ]; then
    echo "[wordpress] Downloading WordPress..."
    wp core download --path="$WP_DIR" --allow-root
  else
    echo "[wordpress] WordPress core already downloaded (on volume), skipping download step."
  fi

  echo "[wordpress] Creating wp-config.php..."
  wp config create \
    --path="$WP_DIR" \
    --dbname="$SQL_DATABASE" \
    --dbuser="$SQL_USER" \
    --dbpass="$DB_PASS" \
    --dbhost="$SQL_HOST" \
    --dbcharset="utf8mb4" \
    --skip-check \
    --allow-root

  # Make the script more durable: we always ensure a full successful install
  # even if this container restarted or the previous run partially failed.
  # The old `if [ ! -f wp-config.php ]` meant once the file existed we would
  # skip the entire wp core install on every future start.
fi

# At this point we have (or just created) wp-config.php.
# Wait until the app DB user can actually connect.
echo "[wordpress] Waiting until MariaDB accepts ${SQL_USER}@% from inside the network..."
for i in $(seq 1 120); do
  if wp db check --path="$WP_DIR" --allow-root > /dev/null 2>&1; then
    echo "[wordpress] DB check passed on attempt $i"
    break
  fi
  sleep 2
done

# Now guarantee that the site is fully installed (tables + options + admin user).
# This block runs every time the container starts until `is-installed` reports true.
if ! wp core is-installed --allow-root --path="$WP_DIR" 2>/dev/null; then
  echo "[wordpress] Site not installed yet — running wp core install..."
  wp core install \
    --path="$WP_DIR" \
    --url="https://$DOMAIN" \
    --title="${WP_TITLE:-Inception}" \
    --admin_user="${WP_ADMIN_USER:-wp_supervisor}" \
    --admin_password="$WP_ADMIN_PASS" \
    --admin_email="${WP_ADMIN_EMAIL:-admin@$DOMAIN}" \
    --skip-email \
    --allow-root || {
      echo "[wordpress] First core install attempt failed, retrying in loop..."
    }

  # Strong retry loop around the install + secondary user creation
  for attempt in $(seq 1 30); do
    if wp core is-installed --allow-root --path="$WP_DIR" 2>/dev/null; then
      echo "[wordpress] Core install detected as successful on attempt $attempt"
      break
    fi

    echo "[wordpress] Installing core (attempt $attempt)..."
    wp core install \
      --path="$WP_DIR" \
      --url="https://$DOMAIN" \
      --title="${WP_TITLE:-Inception}" \
      --admin_user="${WP_ADMIN_USER:-wp_supervisor}" \
      --admin_password="$WP_ADMIN_PASS" \
      --admin_email="${WP_ADMIN_EMAIL:-admin@$DOMAIN}" \
      --skip-email \
      --allow-root || true

    if [ -n "${WP_USER}" ]; then
      wp user create \
        "${WP_USER}" \
        "${WP_USER_EMAIL:-user@$DOMAIN}" \
        --role=author \
        --user_pass="$WP_USER_PASS" \
        --allow-root --path="$WP_DIR" || true
    fi

    # Basic settings only on successful path
    wp option update blogdescription "Born to code - 42 Inception" --allow-root --path="$WP_DIR" || true

    sleep 3
  done
else
  echo "[wordpress] Core is already installed according to wp-cli - skipping install."
fi

# Always make sure permissions are sane (harmless on restarts)
find "$WP_DIR" -type d -exec chmod 755 {} \; 2>/dev/null || true
find "$WP_DIR" -type f -exec chmod 644 {} \; 2>/dev/null || true
chown -R www-data:www-data "$WP_DIR" 2>/dev/null || true

echo "[wordpress] Starting php-fpm..."
mkdir -p /run/php
exec php-fpm7.4 -F
