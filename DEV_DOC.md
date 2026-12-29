# Developer Documentation

## Development Environment Setup

### Prerequisites

1. **Docker Engine** (version 20.10+)
   ```bash
   # Install Docker on Debian/Ubuntu
   sudo apt-get update
   sudo apt-get install docker.io
   sudo systemctl enable docker
   sudo systemctl start docker
   ```

2. **Docker Compose Plugin**
   ```bash
   # Install Docker Compose plugin
   sudo apt-get install docker-compose-plugin
   ```

3. **User Permissions**
   ```bash
   # Add user to docker group
   sudo usermod -aG docker $USER
   newgrp docker
   ```

### Project Configuration

#### Environment Variables

Edit `srcs/.env` to configure:

```bash
# Domain configuration
DOMAIN_NAME=hasaliho.42.fr

# WordPress configuration
WP_TITLE=Inception
WP_ADMIN_USER=wp_boss
WP_ADMIN_EMAIL=boss@hasaliho.42.fr
WP_USER=wp_author
WP_USER_EMAIL=author@hasaliho.42.fr

# Database configuration
SQL_DATABASE=wordpress_db
SQL_USER=wp_user
SQL_HOST=mariadb

# Volume paths on host
DATA_DIR=/home/hasaliho/data
```

#### Docker Secrets

Create the following files in `secrets/`:

1. **db_root_password.txt** - MariaDB root password
2. **db_password.txt** - WordPress database user password
3. **credentials.txt** - WordPress admin password
4. **wp_user_password.txt** - WordPress secondary user password

Example:
```bash
echo "your_secure_password" > secrets/db_root_password.txt
```

## Building and Running

### Build Images

```bash
make build
```

This will:
1. Create data directories (`/home/hasaliho/data/`)
2. Build all Docker images from their Dockerfiles
3. Tag images with service names

### Start Services

```bash
make up
```

Or build and start together:
```bash
make
```

### View Service Status

```bash
docker compose -f srcs/docker-compose.yml ps
```

### View Logs

```bash
# All services
make logs

# Specific service
docker logs nginx
docker logs wordpress
docker logs mariadb
```

## Container Management

### Accessing Containers

```bash
# Access NGINX container
docker exec -it nginx sh

# Access WordPress container
docker exec -it wordpress sh

# Access MariaDB container
docker exec -it mariadb sh
```

### Database Access

```bash
# Access MariaDB CLI
docker exec -it mariadb mysql -u root -p

# Or using the WordPress database user
docker exec -it mariadb mysql -u wp_user -p wordpress_db
```

### WordPress CLI

```bash
# Run WP-CLI commands
docker exec -it wordpress wp --info --allow-root
docker exec -it wordpress wp plugin list --allow-root
docker exec -it wordpress wp theme list --allow-root
```

## Data Storage

### Volume Locations

All persistent data is stored at:
```
/home/hasaliho/data/
├── mariadb/    # MariaDB data files
└── wordpress/  # WordPress files
```

### Backup

```bash
# Backup MariaDB data
sudo cp -r /home/hasaliho/data/mariadb /backup/mariadb_$(date +%Y%m%d)

# Backup WordPress files
sudo cp -r /home/hasaliho/data/wordpress /backup/wordpress_$(date +%Y%m%d)

# Export database
docker exec mariadb mysqldump -u root -p wordpress_db > backup.sql
```

### Restore

```bash
# Restore MariaDB data
sudo cp -r /backup/mariadb_20240101 /home/hasaliho/data/mariadb

# Restore WordPress files
sudo cp -r /backup/wordpress_20240101 /home/hasaliho/data/wordpress

# Import database
docker exec -i mariadb mysql -u root -p wordpress_db < backup.sql
```

## Development Workflow

### Modifying NGINX Configuration

1. Edit `srcs/requirements/nginx/conf/default.conf`
2. Rebuild and restart:
   ```bash
   make re
   ```

### Modifying WordPress Configuration

1. Edit `srcs/requirements/wordpress/conf/www.conf`
2. Rebuild and restart:
   ```bash
   make re
   ```

### Modifying MariaDB Configuration

1. Edit `srcs/requirements/mariadb/conf/50-server.cnf`
2. Rebuild and restart:
   ```bash
   make re
   ```

### Adding Custom Themes/Plugins

1. Access WordPress container:
   ```bash
   docker exec -it wordpress sh
   ```

2. Install theme/plugin:
   ```bash
   wp theme install theme-name --allow-root
   wp plugin install plugin-name --allow-root
   ```

3. Changes persist in the WordPress volume.

## Docker Compose Architecture

### Services

| Service | Port | Dependencies | Health Check |
|---------|------|--------------|--------------|
| mariadb | 3306 (internal) | None | mysqladmin ping |
| nginx | 443 (exposed) | wordpress | SSL handshake |
| wordpress | 9000 (internal) | mariadb | php-fpm config test |

### Networks

- **inception**: Bridge network connecting all services

### Volumes

- **mariadb_data**: Stores MariaDB data at `/home/hasaliho/data/mariadb`
- **wordpress_data**: Stores WordPress files at `/home/hasaliho/data/wordpress`

### Secrets

- **db_root_password**: MariaDB root password
- **db_password**: WordPress database user password
- **credentials**: WordPress admin password
- **wp_user_password**: WordPress secondary user password

## Troubleshooting

### Build Failures

```bash
# Clean and rebuild
make fclean
make

# Check build logs
docker compose -f srcs/docker-compose.yml build --no-cache
```

### Service Startup Issues

```bash
# Check service logs
docker logs mariadb
docker logs wordpress
docker logs nginx

# Check service health
docker inspect --format='{{.State.Health.Status}}' mariadb
docker inspect --format='{{.State.Health.Status}}' wordpress
```

### Network Issues

```bash
# List Docker networks
docker network ls

# Inspect inception network
docker network inspect srcs_inception

# Test connectivity between containers
docker exec wordpress wp db check --allow-root
```

### Volume Issues

```bash
# List Docker volumes
docker volume ls

# Inspect volume
docker volume inspect srcs_mariadb_data

# Check volume mount points
docker inspect --format='{{json .Mounts}}' mariadb
```

## Security Considerations

1. **Secrets Management**
   - All passwords are stored in Docker secrets
   - Secrets are mounted as files in `/run/secrets/`
   - Never commit secrets to version control

2. **Network Security**
   - Only port 443 is exposed externally
   - Database is not accessible outside Docker network
   - HTTPS is enforced

3. **File Permissions**
   - WordPress files owned by www-data
   - Database files owned by mysql
   - Proper directory permissions (755 for dirs, 644 for files)

## Performance Tuning

### MariaDB

Edit `srcs/requirements/mariadb/conf/50-server.cnf`:
```ini
innodb_buffer_pool_size = 512M  # Increase for more memory
max_connections = 200           # Increase for more concurrent users
```

### PHP-FPM

Edit `srcs/requirements/wordpress/conf/www.conf`:
```ini
pm.max_children = 100           # Increase for more concurrent requests
pm.start_servers = 10           # Increase for faster startup
```

### NGINX

Edit `srcs/requirements/nginx/conf/default.conf`:
```nginx
ssl_session_cache shared:SSL:20m;  # Increase for more SSL sessions
worker_connections 1024;            # Increase in nginx.conf
```

## Testing

### Manual Testing

1. **HTTPS Access**: `curl -k https://hasaliho.42.fr`
2. **HTTP Redirect**: `curl -I http://hasaliho.42.fr` (should fail)
3. **WordPress**: `curl -k https://hasaliho.42.fr/wp-admin/`
4. **Database**: `docker exec mariadb mysqladmin -u root -p status`

### Automated Testing

```bash
# Check all services are running
docker compose -f srcs/docker-compose.yml ps | grep -q "Up"

# Check NGINX responds
curl -k -s -o /dev/null -w "%{http_code}" https://hasaliho.42.fr | grep -q "200"

# Check WordPress is installed
docker exec wordpress wp core is-installed --allow-root
```
