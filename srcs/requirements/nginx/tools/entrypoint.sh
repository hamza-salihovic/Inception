#!/bin/sh
set -e

DOMAIN=${DOMAIN_NAME:-localhost}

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

# Update nginx config with actual domain name
sed -i "s/DOMAIN_PLACEHOLDER/$DOMAIN/g" /etc/nginx/conf.d/default.conf

echo "[NGINX] Starting nginx..."
exec nginx -g "daemon off;"
