#!/bin/sh
set -e

# Read secrets
DB_ROOT_PASS=$(cat /run/secrets/db_root_password)
DB_USER_PASS=$(cat /run/secrets/db_password)

# Environment variables with defaults
SQL_DATABASE=${SQL_DATABASE:-wordpress_db}
SQL_USER=${SQL_USER:-wp_user}
MARIADB_PORT=${MARIADB_PORT:-3306}

# Update MariaDB port from environment
sed -i "s/port            = 3306/port            = $MARIADB_PORT/g" /etc/mysql/mariadb.conf.d/50-server.cnf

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

# Try to connect with root password first (handles reboot case where password was already set)
echo "[MariaDB] Configuring database and users..."
if mysql --socket=/run/mysqld/mysqld.sock -u root -p"${DB_ROOT_PASS}" -e "SELECT 1" > /dev/null 2>&1; then
    echo "[MariaDB] Root password already set, using it..."
    MYSQL_CMD="mysql --socket=/run/mysqld/mysqld.sock -u root -p${DB_ROOT_PASS}"
else
    echo "[MariaDB] Setting root password for first time..."
    mysql --socket=/run/mysqld/mysqld.sock -u root <<-EOSQL
        ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASS}';
        FLUSH PRIVILEGES;
EOSQL
    MYSQL_CMD="mysql --socket=/run/mysqld/mysqld.sock -u root -p${DB_ROOT_PASS}"
fi

# Configure database and users
$MYSQL_CMD <<-EOSQL
    CREATE DATABASE IF NOT EXISTS \`${SQL_DATABASE}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
    
    CREATE USER IF NOT EXISTS '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
    ALTER USER '${SQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PASS}';
    GRANT ALL PRIVILEGES ON \`${SQL_DATABASE}\`.* TO '${SQL_USER}'@'%';
    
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
