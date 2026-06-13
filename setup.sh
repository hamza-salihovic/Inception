#!/bin/bash

# Inception setup script
# Creates .env file and secrets directory with passwords
# Run this once after cloning the repo on a new VM

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

BASE="$(cd "$(dirname "$0")" && pwd)"
SEC="$BASE/secrets"
ENV="$BASE/srcs/.env"

echo ""
echo "=== Inception Setup ==="
echo ""

# --- Domain ---
read -p "Domain name [hasaliho.42.fr]: " DOMAIN
DOMAIN="${DOMAIN:-hasaliho.42.fr}"
LOGIN="${DOMAIN%%.*}"

# --- WordPress ---
read -p "WordPress site title [Inception]: " WP_TITLE
WP_TITLE="${WP_TITLE:-Inception}"

read -p "WordPress admin username (must NOT contain admin) [wp_boss]: " WP_ADMIN_USER
WP_ADMIN_USER="${WP_ADMIN_USER:-wp_boss}"

read -p "WordPress admin email [boss@${DOMAIN}]: " WP_ADMIN_EMAIL
WP_ADMIN_EMAIL="${WP_ADMIN_EMAIL:-boss@${DOMAIN}}"

read -p "WordPress regular username [wp_author]: " WP_USER
WP_USER="${WP_USER:-wp_author}"

read -p "WordPress regular user email [author@${DOMAIN}]: " WP_USER_EMAIL
WP_USER_EMAIL="${WP_USER_EMAIL:-author@${DOMAIN}}"

# --- Database ---
read -p "Database name [wordpress_db]: " SQL_DATABASE
SQL_DATABASE="${SQL_DATABASE:-wordpress_db}"

read -p "Database user [wp_user]: " SQL_USER
SQL_USER="${SQL_USER:-wp_user}"

# --- Passwords ---
echo ""
echo "--- Passwords (input is hidden) ---"

read -s -p "MariaDB root password: " DB_ROOT_PASS
echo ""
read -s -p "MariaDB user password: " DB_USER_PASS
echo ""
read -s -p "WordPress admin password: " WP_ADMIN_PASS
echo ""
read -s -p "WordPress user password: " WP_USER_PASS
echo ""

# --- Validate ---
if [ -z "$DB_ROOT_PASS" ] || [ -z "$DB_USER_PASS" ] || [ -z "$WP_ADMIN_PASS" ] || [ -z "$WP_USER_PASS" ]; then
    echo -e "${RED}Error: All passwords are required.${NC}"
    exit 1
fi

# --- Confirm ---
echo ""
echo "=== Configuration ==="
echo "Domain:           $DOMAIN"
echo "WP Title:         $WP_TITLE"
echo "WP Admin:         $WP_ADMIN_USER"
echo "WP User:          $WP_USER"
echo "Database:         $SQL_DATABASE"
echo "DB User:          $SQL_USER"
echo "Data directory:   /home/${LOGIN}/data"
echo ""
read -p "Proceed? (y/n): " CONFIRM
if [ "$CONFIRM" != "y" ]; then
    echo "Aborted."
    exit 0
fi

# --- Create .env ---
echo -e "${GREEN}Creating srcs/.env...${NC}"
mkdir -p "$BASE/srcs"
cat > "$ENV" <<ENVEOF
# Domain configuration
DOMAIN_NAME=${DOMAIN}

# WordPress configuration
WP_TITLE=${WP_TITLE}
WP_ADMIN_USER=${WP_ADMIN_USER}
WP_ADMIN_EMAIL=${WP_ADMIN_EMAIL}
WP_USER=${WP_USER}
WP_USER_EMAIL=${WP_USER_EMAIL}

# Database configuration
SQL_DATABASE=${SQL_DATABASE}
SQL_USER=${SQL_USER}
SQL_HOST=mariadb

# Volume paths on host
DATA_DIR=/home/${LOGIN}/data
ENVEOF

# --- Create secrets ---
echo -e "${GREEN}Creating secrets...${NC}"
mkdir -p "$SEC"
echo -n "$DB_ROOT_PASS" > "$SEC/db_root_password.txt"
echo -n "$DB_USER_PASS" > "$SEC/db_password.txt"
echo -n "$WP_ADMIN_PASS" > "$SEC/credentials.txt"
echo -n "$WP_USER_PASS" > "$SEC/wp_user_password.txt"

# --- Set permissions ---
chmod 600 "$SEC"/*.txt
chmod 644 "$ENV"

echo ""
echo -e "${GREEN}Setup complete!${NC}"
echo ""
echo "Next steps:"
echo "  1. Build and start:  make"
echo "  2. Open in browser:  https://${DOMAIN}"
echo ""
