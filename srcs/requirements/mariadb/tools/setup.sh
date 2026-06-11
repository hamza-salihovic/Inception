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

if [ ! -d "/var/lib/mysql/mysql" ]; then
  echo "[MariaDB] Initializing data directory..."
  mariadb-install-db --user=mysql --datadir=/var/lib/mysql --skip-test-db > /dev/null

  # Start temporary server for initialization
  echo "[MariaDB] Starting temporary server for setup..."
  mysqld --user=mysql --skip-networking --socket=/tmp/mysql.sock &
  pid="$!"

  # Wait for server
  for i in $(seq 1 30); do
    if mysqladmin --socket=/tmp/mysql.sock ping --silent; then
      break
    fi
    sleep 1
  done

  echo "[MariaDB] Setting root password and creating database/user..."
  mysql --socket=/tmp/mysql.sock <<-EOSQL
    -- Remove anonymous users
    DELETE FROM mysql.user WHERE User='';
    -- Disallow root login remotely
    DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');
    -- Drop test database
    DROP DATABASE IF EXISTS test;
    DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';

    -- Set root password
    ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASS}';
    FLUSH PRIVILEGES;

    -- Create database
    CREATE DATABASE IF NOT EXISTS \`${SQL_DATABASE}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

    -- Create application user
    CREATE USER IF NOT EXISTS '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
    GRANT ALL PRIVILEGES ON \`${SQL_DATABASE}\`.* TO '${SQL_USER}'@'%';

    FLUSH PRIVILEGES;
EOSQL

  # Stop temp server
  if kill -s TERM "$pid" 2>/dev/null; then
    wait "$pid" 2>/dev/null || true
  fi
  echo "[MariaDB] Database initialization complete."
else
  echo "[MariaDB] Data directory already present, skipping init."
fi

# Make runtime dir if needed
mkdir -p /run/mysqld
chown mysql:mysql /run/mysqld

echo "[MariaDB] Starting MariaDB server..."
exec mysqld --user=mysql
