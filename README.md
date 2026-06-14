*This project has been created as part of the 42 curriculum by hasaliho.*

# Inception

A system administration project that sets up a small infrastructure using Docker containers. The project implements a WordPress website with NGINX as a reverse proxy and MariaDB as the database, all running in separate Docker containers orchestrated by Docker Compose.

## Description

This project demonstrates containerization concepts by creating a multi-service architecture where each service runs in its own isolated container. The setup includes:

- **NGINX**: Web server configured as a reverse proxy with TLS/SSL encryption (port 443 only)
- **WordPress**: Content management system running with PHP-FPM
- **MariaDB**: Database server for WordPress data persistence

The architecture follows Docker best practices with:
- Named volumes for data persistence
- Docker networks for inter-container communication
- Docker secrets for secure credential management
- Health checks for service availability monitoring
- Automatic restart policies for fault tolerance

## Project Structure

```
Inception/
├── Makefile                    # Build and management commands
├── README.md                   # Project documentation
├── USER_DOC.md                 # End-user documentation
├── DEV_DOC.md                  # Developer documentation
├── secrets/                    # Docker secrets (not committed to git)
│   ├── credentials.txt         # WordPress admin password
│   ├── db_password.txt         # Database user password
│   ├── db_root_password.txt    # Database root password
│   └── wp_user_password.txt    # WordPress user password
└── srcs/
    ├── .env                    # Environment variables
    ├── docker-compose.yml      # Service orchestration
    └── requirements/
        ├── mariadb/            # Database service
        │   ├── Dockerfile
        │   ├── conf/
        │   │   └── 50-server.cnf
        │   └── tools/
        │       └── setup.sh
        ├── nginx/              # Web server service
        │   ├── Dockerfile
        │   ├── conf/
        │   │   └── default.conf
        │   └── tools/
        │       └── entrypoint.sh
        └── wordpress/          # CMS service
            ├── Dockerfile
            ├── conf/
            │   └── www.conf
            └── tools/
                └── setup.sh
```

## Instructions

### Prerequisites

- Docker Engine installed
- Docker Compose plugin installed
- User added to the `docker` group

### Quick Start

1. **Clone the repository:**
   ```bash
   git clone <repository-url> inception
   cd inception
   ```

2. **Create secrets files:**
   Create the following files in the `secrets/` directory with your passwords:
   - `db_root_password.txt` - MariaDB root password
   - `db_password.txt` - WordPress database user password
   - `credentials.txt` - WordPress admin password
   - `wp_user_password.txt` - WordPress secondary user password

3. **Configure environment variables:**
   Edit `srcs/.env` to customize:
   - `DOMAIN_NAME` - Your domain (default: hasaliho.42.fr)
   - `WP_TITLE` - WordPress site title
   - `WP_ADMIN_USER` - Admin username (cannot contain "admin")
   - Other WordPress and database settings

4. **Build and start:**
   ```bash
   make
   ```

5. **Add domain to /etc/hosts:**
   ```bash
   echo "127.0.0.1 hasaliho.42.fr" | sudo tee -a /etc/hosts
   ```

6. **Access the site:**
   Open https://hasaliho.42.fr in your browser

### Management Commands

| Command | Description |
|---------|-------------|
| `make` | Build and start all services |
| `make build` | Build Docker images |
| `make up` | Start all services |
| `make down` | Stop and remove containers |
| `make stop` | Stop services |
| `make start` | Start stopped services |
| `make restart` | Restart all services |
| `make logs` | View service logs |
| `make clean` | Stop services and remove volumes |
| `make fclean` | Full cleanup including Docker cache |
| `make re` | Rebuild everything from scratch |

## Design Choices

### Virtual Machines vs Docker

| Aspect | Virtual Machines | Docker |
|--------|-----------------|--------|
| Resource Usage | Heavy (full OS) | Lightweight (shared kernel) |
| Startup Time | Minutes | Seconds |
| Isolation | Complete | Process-level |
| Portability | Limited | Highly portable |
| Overhead | High | Minimal |

Docker containers share the host OS kernel, making them significantly more efficient than VMs for this use case.

### Secrets vs Environment Variables

| Aspect | Secrets | Environment Variables |
|--------|---------|----------------------|
| Security | Encrypted at rest | Plain text in process |
| Visibility | Not shown in `docker inspect` | Visible in `docker inspect` |
| Use Case | Passwords, API keys | Configuration, non-sensitive data |
| Management | Docker secrets API | Shell environment |

We use Docker secrets for all sensitive data (passwords) and environment variables for configuration (domain names, usernames).

### Docker Network vs Host Network

| Aspect | Docker Network | Host Network |
|--------|---------------|--------------|
| Isolation | Container-level | None |
| Port Management | Explicit mapping | Shares host ports |
| Security | Better | Reduced |
| DNS Resolution | Built-in | Manual |

We use a custom bridge network (`inception`) for inter-container communication, providing isolation while allowing services to communicate by name.

### Docker Volumes vs Bind Mounts

| Aspect | Docker Volumes | Bind Mounts |
|--------|---------------|-------------|
| Management | Docker-managed | Host-managed |
| Portability | High | Low |
| Backup | Easy | Manual |
| Performance | Optimized | Host-dependent |

We use named volumes with driver options to store data at specific host paths (`/home/hasaliho/data/`), combining the management benefits of Docker volumes with the accessibility of bind mounts.

## Resources

- [Docker Documentation](https://docs.docker.com/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [NGINX Documentation](https://nginx.org/en/docs/)
- [WordPress Documentation](https://wordpress.org/documentation/)
- [MariaDB Documentation](https://mariadb.com/kb/en/)
- [Docker Security Best Practices](https://docs.docker.com/develop/security-best-practices/)

### AI Usage

AI tools were used for:
- Generating boilerplate configuration files
- Suggesting Docker best practices
- Debugging container networking issues
- Optimizing Dockerfile layer caching

## Useful Commands

### Project Management

```bash
make                    # Build and start everything
make build              # Build Docker images only
make up                 # Start containers
make down               # Stop and remove containers
make restart            # Restart all services
make logs               # View all service logs
make clean              # Stop and remove containers + volumes
make re                 # Full rebuild from scratch
```

### Container Inspection

```bash
# List running containers
docker compose -f srcs/docker-compose.yml ps

# View logs for a specific service
docker logs nginx
docker logs wordpress
docker logs mariadb

# Enter a container
docker exec -it nginx sh
docker exec -it wordpress sh
docker exec -it mariadb sh
```

### Volumes

```bash
# List volumes
docker volume ls

# Inspect volume (verify /home/login/data path)
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data
```

### Network

```bash
# List networks
docker network ls

# Inspect the inception network
docker network inspect srcs_inception

# Test connectivity between containers
docker exec -it wordpress ping mariadb
```

### TLS Verification

```bash
# Check TLS protocol version
echo | openssl s_client -connect localhost:443 2>/dev/null | grep "Protocol"

# View certificate details
echo | openssl s_client -connect localhost:443 2>/dev/null | openssl x509 -text -noout | head -20
```

### WordPress

```bash
# List WordPress users
docker exec wordpress wp user list --allow-root

# Check if WordPress is installed
docker exec wordpress wp core is-installed --allow-root

# Update site title
docker exec wordpress wp option update blogname "New Title" --allow-root

# Update site description
docker exec wordpress wp option update blogdescription "New Description" --allow-root
```

### MariaDB

```bash
# Access MariaDB as root
docker exec -it mariadb mysql -u root -p$(cat secrets/db_root_password)

# Access MariaDB as WordPress user
docker exec -it mariadb mysql -u wp_user -p$(cat secrets/db_password) wordpress_db

# List databases
docker exec mariadb mysql -u root -p$(cat secrets/db_root_password) -e "SHOW DATABASES;"

# List WordPress tables
docker exec mariadb mysql -u root -p$(cat secrets/db_root_password) -e "USE wordpress_db; SHOW TABLES;"
```

### Configuration Modification (may be requested during evaluation)

```bash
# Change NGINX port: edit srcs/requirements/nginx/conf/default.conf
#   listen 8443 ssl http2;
# Then edit srcs/docker-compose.yml ports:
#   ports: "8443:8443"
# Then rebuild:
make re

# Change PHP-FPM port: edit srcs/requirements/wordpress/conf/www.conf
#   listen = 9001;
# Then edit srcs/requirements/nginx/conf/default.conf
#   fastcgi_pass wordpress:9001;
# Then rebuild:
make re
```

### Nuclear Option (start completely fresh)

```bash
docker stop $(docker ps -qa)
docker rm $(docker ps -qa)
docker rmi -f $(docker images -qa)
docker volume rm $(docker volume ls -q)
docker network rm $(docker network ls -q) 2>/dev/null
make
```
