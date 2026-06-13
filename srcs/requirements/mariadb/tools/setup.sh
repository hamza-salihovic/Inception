#!/bin/sh
set -e

# Read secrets
DB_ROOT_PASS=$(cat /run/secrets/db_root_password)
DB_USER_PASS=$(cat /run/secrets/db_password)

# Environment variables with defaults
SQL_DATABASE=${SQL_DATABASE:-wordpress_db}
SQL_USER=${SQL_USER:-wp_user}

echo "[MariaDB] Initializing..."

# Initialize database if needed
if [ ! -d "/var/lib/mysql/mysql" ]; then
    echo "[MariaDB] First run - initializing data directory..."
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql --skip-test-db > /dev/null 2>&1
fi

# Ensure run directory exists
mkdir -p /run/mysqld
chown mysql:mysql /run/mysqld

# Start temporary server for setup
echo "[MariaDB] Starting temporary server for configuration..."
mysqld --user=mysql --skip-networking --socket=/run/mysqld/mysqld.sock &
MYSQLD_PID=$!

# Wait for server to be ready
for i in $(seq 1 30); do
    if mysqladmin --socket=/run/mysqld/mysqld.sock ping --silent 2>/dev/null; then
        break
    fi
    sleep 1
done

# Configure database and users
echo "[MariaDB] Configuring database and users..."
mysql --socket=/run/mysqld/mysqld.sock <<-EOSQL
    -- Set root password
    ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASS}';
    
    -- Create database
    CREATE DATABASE IF NOT EXISTS \`${SQL_DATABASE}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
    
    -- Create application user
    CREATE USER IF NOT EXISTS '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
    ALTER USER '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
    GRANT ALL PRIVILEGES ON \`${SQL_DATABASE}\`.* TO '${SQL_USER}'@'%';
    
    -- Remove anonymous users and test database
    DELETE FROM mysql.user WHERE User='';
    DROP DATABASE IF EXISTS test;
    DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';
    
    FLUSH PRIVILEGES;
EOSQL

# Stop temporary server
echo "[MariaDB] Stopping temporary server..."
kill $MYSQLD_PID
wait $MYSQLD_PID 2>/dev/null || true

echo "[MariaDB] Starting production server..."
exec mysqld --user=mysql
