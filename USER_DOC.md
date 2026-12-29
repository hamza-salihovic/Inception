# User Documentation

## Overview

The Inception project provides a complete WordPress website running in Docker containers. This documentation explains how to use and manage the services.

## Services

The infrastructure consists of three main services:

1. **NGINX** - Web server handling HTTPS traffic (port 443)
2. **WordPress** - Content management system for the website
3. **MariaDB** - Database server storing WordPress data

## Getting Started

### Starting the Services

To start all services:
```bash
make
```

Or if services are already built:
```bash
make up
```

### Accessing the Website

1. Ensure the domain is in your `/etc/hosts` file:
   ```bash
   echo "127.0.0.1 hasaliho.42.fr" | sudo tee -a /etc/hosts
   ```

2. Open your browser and navigate to:
   ```
   https://hasaliho.42.fr
   ```

3. You will see a security warning (self-signed certificate). Click "Advanced" and "Proceed" to continue.

### WordPress Administration

To access the WordPress admin panel:

1. Navigate to: `https://hasaliho.42.fr/wp-admin`
2. Login with your credentials:
   - **Username**: Check `srcs/.env` for `WP_ADMIN_USER`
   - **Password**: Check `secrets/credentials.txt`

### Default Credentials

| User | Username | Password Location |
|------|----------|-------------------|
| Administrator | wp_boss | secrets/credentials.txt |
| Author | wp_author | secrets/wp_user_password.txt |

**Important**: Change these passwords after first login!

## Managing Services

### Stop Services
```bash
make stop
```

### Start Services
```bash
make start
```

### Restart Services
```bash
make restart
```

### View Logs
```bash
make logs
```

### Stop and Remove Everything
```bash
make clean
```

### Full Cleanup (including Docker cache)
```bash
make fclean
```

### Rebuild from Scratch
```bash
make re
```

## Checking Service Status

To check if services are running:
```bash
docker compose -f srcs/docker-compose.yml ps
```

To check service health:
```bash
docker compose -f srcs/docker-compose.yml ps --format "table {{.Name}}\t{{.Status}}"
```

## Data Storage

All persistent data is stored in:
```
/home/hasaliho/data/
├── mariadb/    # Database files
└── wordpress/  # Website files
```

**Note**: Deleting these directories will result in data loss!

## Troubleshooting

### Services won't start
1. Check if Docker is running: `docker info`
2. Check service logs: `make logs`
3. Ensure ports are not in use: `sudo lsof -i :443`

### Cannot access website
1. Verify domain in `/etc/hosts`
2. Check NGINX logs: `docker logs nginx`
3. Ensure services are healthy: `docker compose -f srcs/docker-compose.yml ps`

### Database connection errors
1. Check MariaDB logs: `docker logs mariadb`
2. Verify secrets files exist and are readable
3. Restart services: `make restart`

### WordPress shows installation page
1. Wait for WordPress setup to complete (may take 2-3 minutes on first run)
2. Check WordPress logs: `docker logs wordpress`
3. Verify database connectivity

## Security Notes

- All passwords are stored in Docker secrets (not in environment variables)
- HTTPS is enforced (HTTP is blocked)
- Self-signed TLS certificate is used
- Database is not exposed outside the Docker network
- WordPress files are owned by www-data user

## Support

For issues or questions:
1. Check service logs: `make logs`
2. Review this documentation
3. Check the README.md for technical details
