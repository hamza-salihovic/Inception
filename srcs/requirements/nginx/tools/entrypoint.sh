#!/bin/sh
set -e

DOMAIN=${DOMAIN_NAME:-localhost}

CERT_DIR=/etc/nginx/ssl
CERT_FILE="$CERT_DIR/$DOMAIN.crt"
KEY_FILE="$CERT_DIR/$DOMAIN.key"

mkdir -p "$CERT_DIR"

if [ ! -f "$CERT_FILE" ] || [ ! -f "$KEY_FILE" ]; then
  echo "[nginx] Generating self-signed TLS certificate for $DOMAIN ..."
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -subj "/C=FR/ST=IDF/L=Paris/O=42School/OU=Inception/CN=$DOMAIN" \
    -keyout "$KEY_FILE" \
    -out "$CERT_FILE"
  chmod 600 "$KEY_FILE" "$CERT_FILE"
else
  echo "[nginx] TLS certs already present."
fi

# Replace ${DOMAIN_NAME} placeholder in the site config if present at runtime
if [ -f /etc/nginx/conf.d/default.conf ]; then
  sed -i "s|\${DOMAIN_NAME}|$DOMAIN|g" /etc/nginx/conf.d/default.conf || true
fi

echo "[nginx] Starting nginx..."
exec nginx -g "daemon off;"
