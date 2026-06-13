# Inception Project Baseline Learning Guide

## Project overview

The 42 Inception project is a system administration exercise that requires building a small infrastructure using Docker. The goal is to set up multiple services — each running in its own container — orchestrated by Docker Compose, with persistent storage, networking, and TLS encryption.

### What this project demonstrates

- Container isolation: each service runs in a dedicated container
- Container orchestration: Docker Compose manages build, startup order, networking, and restart policies
- Persistent storage: named volumes ensure data survives container recreation
- Network design: a custom bridge network allows inter-container communication without exposing internal services
- TLS termination: NGINX handles all HTTPS traffic on port 443 only
- Credential management: Docker secrets store sensitive data separately from configuration

### Services included

| Service | Role | Port |
|---------|------|------|
| `nginx` | Reverse proxy, TLS termination | 443 (exposed) |
| `wordpress` | CMS with PHP-FPM | 9000 (internal) |
| `mariadb` | Database server | 3306 (internal) |

### Current state

The project is functional on the VM (`hasaliho`). All three containers build, start, and communicate. WordPress is fully installed with two users. Persistence survives reboots.

---

## Subject requirements

The Inception subject requires the following. Every item below is a potential evaluation checkpoint.

### Mandatory requirements

1. **Separate containers**: one Dockerfile per service (`nginx`, `wordpress`, `mariadb`). Each container runs exactly one main process.
2. **Docker Compose orchestration**: `docker-compose.yml` must define all services, volumes, networks, and secrets.
3. **Makefile at root**: must build and launch the entire infrastructure using `docker compose`.
4. **`srcs/` folder**: all configuration files, Dockerfiles, and scripts must be inside `srcs/`.
5. **Base image**: must use the penultimate stable version of Alpine or Debian. We use `debian:bookworm` (Debian 12).
6. **No ready-made images**: you must write your own Dockerfiles. Pulling from DockerHub (except base OS) is forbidden.
7. **NGINX with TLS**: must listen on port 443 only, using TLSv1.2 or TLSv1.3. HTTP (port 80) must not serve content.
8. **WordPress with php-fpm**: must be installed and configured. No NGINX in this container.
9. **MariaDB only**: no NGINX in this container.
10. **Named volumes**: two named volumes for database data and WordPress files. Bind mounts are not allowed. Data must be stored at `/home/<login>/data/`.
11. **Docker network**: a custom network connecting all containers. `network: host` and `--link` are forbidden.
12. **Restart policy**: containers must restart automatically on crash (`restart: unless-stopped`).
13. **No infinite loops**: no `tail -f`, `sleep infinity`, `while true`, or `bash` as entrypoint.
14. **No passwords in Dockerfiles**: credentials must come from environment variables or Docker secrets via a `.env` file.
15. **Domain name**: must be `<login>.42.fr` (our login is `hasaliho`, so `hasaliho.42.fr`).
16. **WordPress users**: two users required. The administrator username must NOT contain `admin` or `Admin`.
17. **`.env` file**: environment variables must be stored in a `.env` file.
18. **Docker secrets**: recommended for sensitive data (passwords). We use them.
19. **Documentation**: `README.md`, `USER_DOC.md`, `DEV_DOC.md` must be at the root.

### What the evaluator will check

- `docker compose ps` — all containers healthy
- `docker network ls` — network exists
- `docker volume ls` — volumes exist
- `docker volume inspect` — data paths at `/home/hasaliho/data/`
- Browser: `https://hasaliho.42.fr` — WordPress site loads (not installation page)
- Browser: `http://hasaliho.42.fr` — must fail (no HTTP)
- `openssl s_client` — TLSv1.2/1.3 verified
- WordPress admin panel — two users, admin name has no "admin" in it
- Reboot + `make` — everything still works (persistence)

---

## Infrastructure architecture

### High-level design

```
Browser
   │
   │ HTTPS (port 443)
   ▼
┌─────────┐
│  NGINX  │  TLS termination, reverse proxy
└────┬────┘
     │ FastCGI (port 9000)
     ▼
┌───────────┐
│ WordPress │  PHP-FPM processes WordPress
│ (php-fpm) │
└────┬──────┘
     │ MySQL protocol (port 3306)
     ▼
┌─────────┐
│ MariaDB │  Database storage
└─────────┘
```

### Request flow

1. Browser sends HTTPS request to `hasaliho.42.fr:443`
2. NGINX terminates TLS, decrypts the request
3. For `.php` files, NGINX forwards via FastCGI to `wordpress:9000`
4. PHP-FPM processes the PHP code
5. WordPress queries MariaDB via the `inception` network
6. Response flows back: MariaDB → WordPress → NGINX → Browser

### Docker network

All three containers are on a custom bridge network called `inception`. This means:
- Containers can reach each other by service name (e.g., `mariadb`, `wordpress`)
- No container is on the host network
- Only NGINX's port 443 is published to the host

### Volume mounts

| Volume | Container | Mount point | Host path |
|--------|-----------|-------------|-----------|
| `mariadb_data` | mariadb | `/var/lib/mysql` | `/home/hasaliho/data/mariadb` |
| `wordpress_data` | wordpress | `/var/www/html` | `/home/hasaliho/data/wordpress` |
| `wordpress_data` | nginx | `/var/www/html` (read-only) | same as above |

NGINX mounts the WordPress volume read-only because it only needs to serve static files. It cannot write to WordPress files.

---

## Service breakdown

### NGINX

**Why NGINX**: It is a high-performance web server that handles TLS termination and reverse proxying. It serves static files directly and forwards PHP requests to PHP-FPM.

**TLS configuration**:
- Self-signed certificate generated at container startup by `entrypoint.sh`
- Uses `openssl req -x509` with RSA 2048-bit key
- Certificate valid for 365 days
- Protocols restricted to TLSv1.2 and TLSv1.3
- Strong cipher suite with ECDHE key exchange

**Why self-signed**: The subject allows self-signed certificates. A CA-signed certificate would require a real domain and external validation, which is unnecessary for this project.

**PHP forwarding**: The `location ~ \.php$` block uses `fastcgi_pass wordpress:9000` to send PHP requests to the WordPress container. The `wordpress` hostname resolves via Docker DNS on the `inception` network.

**Why port 443 only**: The subject requires NGINX to be the only entry point, on port 443 only. Port 80 is deliberately not configured. This forces all traffic through TLS.

### WordPress and php-fpm

**Why php-fpm**: WordPress is written in PHP. PHP-FPM (FastCGI Process Manager) is the standard way to run PHP as a separate service that accepts FastCGI connections from a web server. It manages a pool of PHP worker processes.

**Why not mod_php**: `mod_php` runs inside Apache, which would require NGINX to be replaced or for WordPress to run its own web server. PHP-FPM keeps the architecture clean: NGINX handles HTTP, PHP-FPM handles PHP.

**WP-CLI**: We install WP-CLI (WordPress Command Line Interface) to automate WordPress installation. The `setup.sh` script uses `wp core install` to create the database tables, set the site URL, create admin and regular users.

**Why `--skip-check`**: The `wp config create` command uses `--skip-check` to skip verifying the database connection during config creation. This is necessary because MariaDB might not be fully ready when WordPress starts creating its config. The actual connection is verified in the wait loop.

**Startup sequence**:
1. Download WordPress core if not present
2. Create `wp-config.php` if not present
3. Wait for MariaDB to accept connections (up to 60 attempts, 2 seconds apart)
4. Install WordPress if not already installed
5. Create two users (admin + regular)
6. Start php-fpm

**Why `exec`**: The final command is `exec php-fpm8.2 -F`. The `exec` replaces the shell process with php-fpm, making php-fpm PID 1. This is important for proper signal handling — when Docker sends SIGTERM to stop the container, php-fpm receives it directly and shuts down gracefully.

### MariaDB

**Why MariaDB**: It is the database that stores all WordPress data — posts, pages, users, settings, plugins, themes.

**Initialization flow**:
1. Check if `/var/lib/mysql/mysql` directory exists
2. If not, run `mariadb-install-db` to initialize the system tables
3. Start a temporary server with `--skip-networking` (socket only)
4. Try connecting with root password (handles reboot case)
5. If first run, set root password
6. Create the application database and user
7. Remove anonymous users and test database
8. Stop temporary server
9. Start production server with `exec mysqld --user=mysql`

**Why a temporary server**: MariaDB needs to be configured (root password, database, user grants) before it can accept network connections. The temporary server runs with `--skip-networking` so only local socket connections are possible during setup.

**Why the reboot fix**: On first run, root has no password. The script sets it. After a reboot, the volume data persists — including the root password. The script now tries connecting with the password first, and only sets it if the connection fails.

**Why `skip-name-resolve`**: In the MariaDB config, `skip-name-resolve` prevents MariaDB from doing DNS lookups for client connections. This improves performance and avoids issues with Docker's internal DNS.

---

## Repository structure

```
Inception/
├── Makefile                              # Build and management targets
├── README.md                             # Project documentation
├── USER_DOC.md                           # End-user guide
├── DEV_DOC.md                            # Developer guide
├── .gitignore                            # Ignores secrets, .env, data dirs
├── secrets/                              # Docker secrets (gitignored)
│   ├── credentials.txt                   # WordPress admin password
│   ├── db_password.txt                   # Database user password
│   ├── db_root_password.txt              # Database root password
│   └── wp_user_password.txt              # WordPress secondary user password
└── srcs/
    ├── .env                              # Environment variables (gitignored)
    ├── docker-compose.yml                # Service orchestration
    └── requirements/
        ├── mariadb/
        │   ├── Dockerfile                # MariaDB container image
        │   ├── conf/
        │   │   └── 50-server.cnf         # MariaDB server configuration
        │   └── tools/
        │       └── setup.sh              # Database initialization script
        ├── nginx/
        │   ├── Dockerfile                # NGINX container image
        │   ├── conf/
        │   │   └── default.conf          # NGINX server block configuration
        │   └── tools/
        │       └── entrypoint.sh         # TLS cert generation + nginx start
        └── wordpress/
            ├── Dockerfile                # WordPress container image
            ├── conf/
            │   └── www.conf              # PHP-FPM pool configuration
            └── tools/
                └── setup.sh              # WordPress installation script
```

### File purposes

| File | Purpose |
|------|---------|
| `Makefile` | Entry point: `make` builds and starts everything |
| `docker-compose.yml` | Defines services, volumes, networks, secrets |
| `.env` | Non-sensitive configuration (domain, usernames, DB name) |
| `secrets/*.txt` | Sensitive data (passwords), mounted as Docker secrets |
| `Dockerfile` (each) | Builds the container image from `debian:bookworm` |
| `50-server.cnf` | MariaDB: bind address, performance, charset |
| `default.conf` | NGINX: TLS config, PHP forwarding, static caching |
| `www.conf` | PHP-FPM: worker pool settings, logging |
| `setup.sh` (mariadb) | Initializes database, creates users, starts server |
| `entrypoint.sh` (nginx) | Generates TLS cert, starts nginx |
| `setup.sh` (wordpress) | Downloads WP, creates config, installs site, starts php-fpm |

---

## Build and startup flow

### Environment setup

1. Clone the repository
2. Create secrets files in `secrets/`:
   ```bash
   echo "your_root_password" > secrets/db_root_password.txt
   echo "your_db_password" > secrets/db_password.txt
   echo "your_admin_password" > secrets/credentials.txt
   echo "your_user_password" > secrets/wp_user_password.txt
   ```
3. Edit `srcs/.env` if needed (domain, usernames, etc.)
4. Add domain to `/etc/hosts`:
   ```bash
   echo "127.0.0.1 hasaliho.42.fr" | sudo tee -a /etc/hosts
   ```

### Build and launch

```bash
make
```

This runs two targets:
1. `build` — creates data directories, runs `docker compose build`
2. `up` — runs `docker compose up -d`

### What happens during build

Each `docker compose build`:
1. Pulls `debian:bookworm` (if not cached)
2. Installs service-specific packages
3. Copies configuration files into the image
4. Sets up entrypoint scripts

### What happens during startup

1. Docker Compose creates the `inception` bridge network
2. Docker creates named volumes (or reuses existing ones)
3. `mariadb` starts first (no dependencies)
4. `mariadb` health check passes → `wordpress` starts
5. `wordpress` health check passes → `nginx` starts
6. NGINX generates TLS certificate if not present
7. NGINX starts listening on port 443

### Stopping and cleaning

```bash
make stop      # Stop containers (keeps volumes)
make down      # Stop and remove containers
make clean     # Stop, remove containers and volumes
make fclean    # Full cleanup: prune Docker, delete host data
make re        # fclean + all (complete rebuild)
```

---

## Technical decisions

| Decision | What was chosen | Why | Trade-off |
|----------|----------------|-----|-----------|
| Base image | `debian:bookworm` | Stable, well-supported, all packages available | Larger than Alpine (~150MB vs ~5MB) |
| TLS cert | Self-signed, generated at startup | Subject allows it, no external dependencies | Browser shows security warning |
| PHP runtime | php-fpm 8.2 | Standard for WordPress with NGINX | Requires separate container |
| WP installation | WP-CLI in shell script | Automates install, idempotent | Script complexity |
| Credential storage | Docker secrets | More secure than env vars | Requires secrets files on disk |
| Volume strategy | Named volumes with driver_opts | Named volumes required by subject, driver_opts for host path | More complex than simple named volumes |
| Entrypoint | Shell script with `exec` | Handles setup then hands off to main process | Script must be careful with PID 1 |
| Database init | Temporary server pattern | Needed to configure users before accepting connections | Adds startup time |

### Decision: Base image choice

**What was needed**: A Linux base for each container.

**Options considered**:
- Alpine Linux: tiny (~5MB), uses `musl` libc, `apk` package manager
- Debian Bookworm: standard (~150MB), uses `glibc`, `apt` package manager

**What was selected**: `debian:bookworm`

**Why**: Debian is the most common base for production containers. All packages (mariadb-server, php-fpm, nginx) are available without workarounds. Alpine can have compatibility issues with `musl` libc for some software. The subject says "penultimate stable version" — Bookworm is Debian 12, which is the current stable (Trixie/13 is not yet released as stable, so Bookworm qualifies).

**Trade-off accepted**: Larger image size. Not a concern for this project since images are built once and cached.

### Decision: TLS certificate generation

**What was needed**: A TLS certificate for NGINX.

**Options considered**:
- Generate at build time (in Dockerfile)
- Generate at runtime (in entrypoint script)
- Pre-generate and COPY into image

**What was selected**: Generate at runtime in `entrypoint.sh`

**Why**: The domain name comes from an environment variable (`DOMAIN_NAME`). If we generated at build time, we'd need to pass the domain as a build arg, which adds complexity. Generating at runtime means the certificate always matches the configured domain. The script checks if the cert already exists (from a previous run) and skips generation if so.

**Trade-off accepted**: First startup is slightly slower due to `openssl` generation. Negligible in practice.

### Decision: Shell scripts as entrypoints

**What was needed**: A way to configure each service before running it.

**Options considered**:
- Run configuration in Dockerfile `RUN` layers
- Use shell scripts as ENTRYPOINT
- Use supervisor or init systems

**What was selected**: Shell scripts as ENTRYPOINT

**Why**: Configuration must happen at runtime because it depends on environment variables and secrets that are only available when the container starts (not at build time). Shell scripts give full control over initialization order. The final command uses `exec` to replace the script with the main process, making it PID 1.

**Trade-off accepted**: Scripts add complexity and must be carefully written. But they provide the flexibility needed for runtime configuration.

### Decision: Docker secrets

**What was needed**: A way to provide passwords to containers.

**Options considered**:
- Environment variables only
- Docker secrets (files mounted at `/run/secrets/`)
- Build args (forbidden — would bake secrets into image)

**What was selected**: Docker secrets for all passwords, environment variables for non-sensitive config.

**Why**: The subject recommends Docker secrets. Secrets are mounted as files, not visible in `docker inspect`, and not baked into images. Environment variables are used for domain name, database name, usernames — things that are not sensitive.

**Trade-off accepted**: Requires maintaining separate secret files. But this is more secure and matches production practices.

---

## Volumes and persistence

### What must survive container recreation

| Data | Stored in | Why it must persist |
|------|-----------|-------------------|
| WordPress database | `mariadb_data` → `/var/lib/mysql` | All posts, pages, users, settings |
| WordPress files | `wordpress_data` → `/var/www/html` | Core files, plugins, themes, uploads |

### Named volumes vs bind mounts

The subject requires **named volumes**, not bind mounts. The difference:

| Type | Definition | Management | Example |
|------|-----------|------------|---------|
| Bind mount | Direct host path in service config | Host-managed | `/host/path:/container/path` |
| Named volume | Docker-managed volume, referenced by name | Docker-managed | `volume_name:/container/path` |

Our implementation uses named volumes with `driver_opts` to control where Docker stores the data on the host:

```yaml
volumes:
  mariadb_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /home/hasaliho/data/mariadb
```

This is still a named volume (you can see it with `docker volume ls`), but the `driver_opts` tell Docker's local driver to use a specific host path. This satisfies both requirements: named volumes AND data at `/home/hasaliho/data/`.

### What breaks without persistence

If volumes were removed:
- All WordPress posts, pages, and user accounts would be lost
- All WordPress plugins, themes, and uploads would be lost
- The MariaDB system tables would need re-initialization
- WordPress would show the installation page again

---

## Networking and security

### Container communication

All containers are on the `inception` bridge network. Docker provides automatic DNS resolution:
- `nginx` can reach `wordpress` by hostname
- `wordpress` can reach `mariadb` by hostname
- `mariadb` is NOT reachable from outside Docker

### Why MariaDB is not exposed

MariaDB listens on port 3306, but no `ports:` mapping exists in the compose file. This means:
- Only containers on the `inception` network can connect
- The host machine cannot connect directly (by design)
- External users cannot reach the database

This is a security best practice: the database should never be directly accessible.

### TLS behavior

- NGINX listens on port 443 with SSL
- The certificate is self-signed (RSA 2048-bit, valid 365 days)
- TLSv1.2 and TLSv1.3 are enabled
- Older protocols (TLSv1.0, TLSv1.1, SSLv3) are disabled
- Strong cipher suite with forward secrecy (ECDHE)

### Security limitations

- Self-signed certificate: browsers show a warning. This is acceptable for the project.
- No rate limiting on NGINX. Not required by the subject.
- No firewall rules. The VM's network security is assumed.
- Passwords in `secrets/*.txt` are plain text on disk. Docker secrets are more secure than environment variables, but still require file-level access control.

---

## Common problems and fixes

| Problem | Root cause | How detected | Fix | Lesson |
|---------|-----------|-------------|-----|--------|
| MariaDB crash loop after reboot | Root password already set from first run, script tried to connect without password | `docker logs mariadb` showed "Access denied" | Modified `setup.sh` to try existing password first, only set on first run | Persistence means state carries over — scripts must handle both fresh and existing states |
| `!includedir` recursion warning | `50-server.cnf` included its own directory | MariaDB logs showed "maximum includerecursion level was reached" | Removed the `!includedir` line from the config | Config files in an included directory must not re-include that directory |
| Permission errors on markdown files | Files created with `600` permissions | `ls -la` showed `-rw-------` | Changed to `644` with `chmod` | Always set appropriate file permissions for multi-user environments |
| `mkdir: cannot create directory '/home/hamza'` | Hardcoded `hamza` username instead of `hasaliho` | Makefile error during `make build` | Replaced all `hamza` references with `hasaliho` | Never hardcode usernames — use variables or detect at runtime |
| Volume names prefixed with project directory | Docker Compose prefixes volume names with the project directory name | `docker volume ls` showed `srcs_mariadb_data` | This is expected Docker Compose behavior | Volume names in `docker volume ls` include the Compose project prefix |

---

## Troubleshooting guide

| Symptom | Likely cause | Verification command | Fix |
|---------|-------------|---------------------|-----|
| Container keeps restarting | Entrypoint script failing | `docker logs <container>` | Check logs, fix script |
| WordPress shows installation page | Database empty or not connected | `docker exec wordpress wp db check --allow-root` | Check MariaDB logs, verify secrets |
| Cannot access `https://hasaliho.42.fr` | Domain not in `/etc/hosts` | `ping hasaliho.42.fr` | Add to `/etc/hosts` |
| NGINX 502 Bad Gateway | WordPress container not healthy | `docker compose ps` | Check WordPress logs |
| MariaDB "Access denied" | Wrong password in secrets | `cat secrets/db_password.txt` | Verify secret files |
| TLS certificate error | Certificate not generated | `docker exec nginx ls /etc/nginx/ssl/` | Check entrypoint.sh logs |
| Volume data lost | Used `make fclean` or `docker volume rm` | `docker volume ls` | Only use `make clean` to keep data |
| Port 443 already in use | Another service using port 443 | `sudo lsof -i :443` | Stop conflicting service |

---

## Evaluation prep

### Likely evaluator questions and model answers

**Q: Why did you separate services into different containers?**

A: Each container runs one main process, following the Docker best practice of single responsibility. This means each service can be built, scaled, updated, and restarted independently. If MariaDB crashes, NGINX and WordPress are unaffected (until they need the database). It also matches the subject requirement of one Dockerfile per service.

**Q: Why use NGINX with TLS?**

A: NGINX handles TLS termination — it decrypts HTTPS traffic and forwards plain HTTP to the backend. This is more efficient than having each backend service handle TLS. NGINX is also a high-performance static file server and reverse proxy. The subject requires port 443 only with TLSv1.2/1.3, and NGINX is the standard choice for this.

**Q: Why use WordPress with php-fpm?**

A: WordPress is written in PHP. PHP-FPM is the standard way to run PHP as a service that accepts FastCGI connections. NGINX cannot execute PHP directly — it forwards `.php` requests to PHP-FPM via the FastCGI protocol on port 9000. This keeps the architecture clean: NGINX handles HTTP, PHP-FPM handles PHP execution.

**Q: Why is MariaDB in its own container?**

A: The database is a separate concern from the web application. Running it in its own container means it has its own filesystem, its own network namespace, and can be managed independently. It also means the database data is isolated in its own volume, making backups and persistence straightforward.

**Q: How do volumes work in your project?**

A: We use two named Docker volumes: `mariadb_data` for the database and `wordpress_data` for WordPress files. These are defined in `docker-compose.yml` with `driver: local` and `driver_opts` that point to specific host paths under `/home/hasaliho/data/`. Named volumes persist data independently of container lifecycle — deleting and recreating containers does not delete the volume data.

**Q: How does the Docker network allow service communication?**

A: All containers are on a custom bridge network called `inception`. Docker provides automatic DNS resolution on bridge networks, so containers can reach each other by service name. For example, WordPress connects to MariaDB using the hostname `mariadb`, which Docker resolves to the MariaDB container's IP address. No `--link` or `network: host` is needed.

**Q: What happens if a container is deleted and recreated?**

A: The container gets a new filesystem, but the named volumes are untouched. MariaDB restarts with the existing data in `/var/lib/mysql`. WordPress restarts with the existing files in `/var/www/html`. The setup scripts detect existing data and skip re-initialization. This is the purpose of persistence.

**Q: How is sensitive configuration handled?**

A: Passwords are stored in Docker secrets (`secrets/*.txt` files), which are mounted as files inside containers at `/run/secrets/`. The setup scripts read passwords from these files using `cat /run/secrets/<name>`. Non-sensitive configuration (domain name, database name, usernames) is stored in the `.env` file and passed as environment variables. No passwords appear in Dockerfiles or docker-compose.yml.

**Q: What was the hardest issue you faced?**

A: After rebooting the VM, MariaDB kept crashing in a loop. The logs showed "Access denied for user 'root'@'localhost'". The root cause was that the setup script tried to connect without a password, but the root password was already set from the first run and persisted in the volume. The fix was to modify the script to try connecting with the existing password first, and only set it if the connection fails. This taught me that persistence means state carries over — scripts must handle both fresh and existing states.

**Q: What would you improve if you had more time?**

A: Several things:
1. Add Redis cache for WordPress performance (bonus)
2. Use a proper CA-signed certificate (e.g., Let's Encrypt) instead of self-signed
3. Add automated backups of the database volume
4. Add monitoring (Prometheus/Grafana) for container health
5. Use multi-stage builds to reduce image size

### Speaking script for evaluation

1. **Subject goal**: "Inception is about setting up a small infrastructure using Docker. I had to create three services — NGINX, WordPress with php-fpm, and MariaDB — each in its own container, with persistent storage, a Docker network, and TLS encryption."

2. **Architecture**: "The architecture is simple: NGINX is the only entry point on port 443. It terminates TLS and forwards PHP requests to WordPress via FastCGI on port 9000. WordPress connects to MariaDB over the Docker network. All three containers are on a custom bridge network called `inception`."

3. **Request flow**: "When you visit `https://hasaliho.42.fr`, the browser connects to NGINX on port 443. NGINX decrypts the TLS, sees it's a PHP request, and forwards it to WordPress's PHP-FPM on port 9000. WordPress queries MariaDB for the page content and sends the response back through NGINX to the browser."

4. **Persistence**: "I use two named volumes: one for the MariaDB database at `/var/lib/mysql` and one for WordPress files at `/var/www/html`. Both are stored on the host at `/home/hasaliho/data/`. If I delete and recreate the containers, the data is still there."

5. **Networking**: "All containers are on a custom bridge network. Docker provides DNS resolution, so WordPress can connect to MariaDB using the hostname `mariadb`. Only NGINX's port 443 is exposed to the host."

6. **Technical choice to defend**: "I chose Debian Bookworm over Alpine because all packages are available without workarides, and the project doesn't need the size optimization of Alpine. The larger image size is a trade-off I accepted for reliability."

7. **Real problem and fix**: "After rebooting, MariaDB kept crashing. The setup script assumed root had no password, but the password was already set from the first run. I fixed it by trying the existing password first. This taught me that persistence scripts must handle both fresh and existing states."

8. **Limitations**: "The main limitation is the self-signed certificate — browsers show a warning. With more time, I'd add Redis for WordPress caching and proper certificate management."

### Common mistakes to avoid during explanation

1. **Don't say "bind mount" when you mean "named volume"**: Know the difference. Our volumes are named volumes with `driver_opts`, not bind mounts.
2. **Don't forget `exec`**: Explain why the final command in each script uses `exec` — it replaces the shell with the main process for proper PID 1 behavior.
3. **Don't skip the reboot test**: The evaluator will test persistence. Be ready to explain what happens when containers are recreated.
4. **Don't confuse `restart: unless-stopped` with `restart: always`**: `unless-stopped` means the container restarts on crash but not if you manually stop it.
5. **Don't forget to explain why port 80 is missing**: The subject requires port 443 only. If the evaluator tries HTTP, it should fail.
6. **Don't say "admin" for the WordPress admin user**: Our admin is `wp_boss`. The subject forbids usernames containing "admin".
7. **Don't forget the `Makefile`**: It must be at the root and must use `docker compose` to build and start.
