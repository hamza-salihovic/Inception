#!/bin/sh
set -e

DOMAIN=${DOMAIN_NAME:-localhost}
PORT=${NGINX_PORT:-443}
FPM_PORT=${PHP_FPM_PORT:-9000}

CERT_DIR=/etc/nginx/ssl
CERT_FILE="$CERT_DIR/$DOMAIN.crt"
KEY_FILE="$CERT_DIR/$DOMAIN.key"

mkdir -p "$CERT_DIR"

# Generate self-signed TLS certificate if not present
if [ ! -f "$CERT_FILE" ] || [ ! -f "$KEY_FILE" ]; then
    echo "[NGINX] Generating self-signed TLS certificate for $DOMAIN..."
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -subj "/C=FR/ST=IDF/L=Paris/O=42School/OU=Inception/CN=$DOMAIN" \
        -keyout "$KEY_FILE" \
        -out "$CERT_FILE" \
        2>/dev/null
    chmod 600 "$KEY_FILE" "$CERT_FILE"
    echo "[NGINX] TLS certificate generated successfully."
else
    echo "[NGINX] TLS certificates already present."
fi

# Host as WordPress sees it: the port is only part of it when it is not 443
SITE_HOST="$DOMAIN"
if [ "$PORT" != "443" ]; then
    SITE_HOST="$DOMAIN:$PORT"
fi

# Update nginx config with actual domain name and ports
# Order matters: FPM_PORT before PORT to avoid partial match
sed -i "s/DOMAIN_PLACEHOLDER/$DOMAIN/g" /etc/nginx/conf.d/default.conf
sed -i "s/SITE_HOST_PLACEHOLDER/$SITE_HOST/g" /etc/nginx/conf.d/default.conf
sed -i "s/FPM_PORT_PLACEHOLDER/$FPM_PORT/g" /etc/nginx/conf.d/default.conf
sed -i "s/PORT_PLACEHOLDER/$PORT/g" /etc/nginx/conf.d/default.conf

echo "[NGINX] Starting nginx on port $PORT..."
exec nginx -g "daemon off;"
