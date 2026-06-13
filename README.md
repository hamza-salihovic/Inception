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
