#!/bin/sh
set -e

# This script runs on container start.
# It ensures the database and users are created on first run using secrets from mounted files.

DB_ROOT_PASS_FILE="/run/secrets/db_root_password"
DB_USER_PASS_FILE="/run/secrets/db_password"

if [ -f "$DB_ROOT_PASS_FILE" ]; then
  DB_ROOT_PASS=$(cat "$DB_ROOT_PASS_FILE")
else
  # Fallback for development (should not happen in proper compose)
  DB_ROOT_PASS=${MYSQL_ROOT_PASSWORD:-root}
fi

if [ -f "$DB_USER_PASS_FILE" ]; then
  DB_USER_PASS=$(cat "$DB_USER_PASS_FILE")
else
  DB_USER_PASS=${MYSQL_PASSWORD:-wpuser}
fi

SQL_DATABASE=${SQL_DATABASE:-wordpress_db}
SQL_USER=${SQL_USER:-wp_db_user}

echo "[MariaDB] Ensuring database and users (idempotent on every start)..."

# Always guarantee the data directory exists (this only runs the expensive init on truly first creation)
if [ ! -d "/var/lib/mysql/mysql" ]; then
  echo "[MariaDB] Initializing data directory (first creation)..."
  mariadb-install-db --user=mysql --datadir=/var/lib/mysql --skip-test-db > /dev/null
fi

# Always start a temporary local server so we can repair/reset the application user and grants.
# This makes the whole thing safe on normal restarts (when volume already exists).
echo "[MariaDB] Starting temporary server to ensure grants..."
mysqld --user=mysql --skip-networking --socket=/tmp/mysql.sock &
pid="$!"

for i in $(seq 1 30); do
  if mysqladmin --socket=/tmp/mysql.sock ping --silent; then
    break
  fi
  sleep 1
done

echo "[MariaDB] Repairing root password + ensuring ${SQL_USER}@% can connect (password comes from secret)..."
mysql --socket=/tmp/mysql.sock <<-EOSQL
  ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASS}';
  FLUSH PRIVILEGES;

  CREATE DATABASE IF NOT EXISTS \`${SQL_DATABASE}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

  -- The critical part: (re)create the app user for any host that can reach us from the Docker network.
  CREATE USER IF NOT EXISTS '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
  ALTER USER '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
  GRANT ALL PRIVILEGES ON \`${SQL_DATABASE}\`.* TO '${SQL_USER}'@'%';

  FLUSH PRIVILEGES;
EOSQL

if kill -s TERM "$pid" 2>/dev/null; then
  wait "$pid" 2>/dev/null || true
fi

echo "[MariaDB] Grants ensured for ${SQL_USER}@%."


# Make runtime dir if needed
mkdir -p /run/mysqld
chown mysql:mysql /run/mysqld

echo "[MariaDB] Starting MariaDB server..."
exec mysqld --user=mysql
