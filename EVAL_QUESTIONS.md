# Inception — Evaluation Explanations and Questions

Based on the official eval sheet. Read this before your defense.

---

## Explanations you must give

The evaluator will ask you to explain these in simple terms. Be ready.

### How Docker and Docker Compose work

> Docker packages an application with everything it needs (code, runtime, libraries) into a container. The container shares the host kernel but is isolated from other containers and the host system. Docker Compose is a tool that lets you define multiple containers in a single `docker-compose.yml` file and manage them together — build, start, stop, and network them with one command.

### Difference between a Docker image with and without Docker Compose

> Without Docker Compose, you run a single container manually with `docker run` and have to specify every option (ports, volumes, network, environment) on the command line. With Docker Compose, you declare all of that in a YAML file, and `docker compose up` handles everything. Compose also manages multi-container setups — startup order, shared networks, and volume definitions — that would be tedious to do manually.

### Benefits of Docker vs VMs

> A VM runs a full operating system with its own kernel, which uses a lot of memory and CPU. A Docker container shares the host kernel and only packages the application and its dependencies, making it much lighter. Containers start in seconds instead of minutes, use less disk space, and are easily portable across machines. VMs give stronger isolation, but for this project Docker's process-level isolation is sufficient.

### Pertinence of the directory structure

> The project requires `srcs/` at the root with `docker-compose.yml` inside it, and each service in its own subfolder under `requirements/`. This separation makes it clear which files belong to which service. The `Makefile` at the root is the single entry point. The `secrets/` folder is separate because it must be gitignored — keeping it at the root makes that easy.

---

## Questions the evaluator will ask

### About Docker Network

**Q: Explain what a Docker network is.**

> A Docker network allows containers to communicate with each other. We use a custom bridge network called `inception`. Containers on the same bridge network can reach each other by service name — Docker provides built-in DNS resolution. For example, WordPress connects to MariaDB using the hostname `mariadb`. The bridge network isolates our containers from the host and from other Docker networks.

### About NGINX

**Q: Why port 443 only?**

> The subject requires NGINX to be the only entry point, using TLS. Port 443 is the standard HTTPS port. Port 80 (HTTP) is deliberately not configured — all traffic must go through TLS.

**Q: How does the TLS certificate work?**

> We generate a self-signed certificate at container startup using OpenSSL. The certificate is valid for 365 days and uses RSA 2048-bit encryption with TLSv1.2 and TLSv1.3. Self-signed means browsers show a warning, but the encryption is real. The subject explicitly allows self-signed certificates.

### About WordPress

**Q: Why php-fpm?**

> WordPress is written in PHP. NGINX cannot execute PHP directly — it can only serve static files. PHP-FPM is a separate service that processes PHP code via the FastCGI protocol. NGINX forwards `.php` requests to PHP-FPM on port 9000, PHP-FPM executes the code, and returns the result.

**Q: How does WordPress connect to the database?**

> WordPress uses `wp-config.php`, which contains the database host (`mariadb`), database name, username, and password. The password comes from a Docker secret mounted at `/run/secrets/db_password`. WordPress connects to MariaDB over the Docker network using the MySQL protocol on port 3306.

### About MariaDB

**Q: How do you log into the database?**

> From inside the MariaDB container:
> ```bash
> docker exec -it mariadb mysql -u root -p$(cat secrets/db_root_password)
> ```
> Or from the WordPress container:
> ```bash
> docker exec -it mariadb mysql -u wp_user -p$(cat secrets/db_password) wordpress_db
> ```

**Q: How do you verify the database is not empty?**

> ```bash
> docker exec mariadb mysql -u root -p$(cat secrets/db_root_password) -e "SHOW DATABASES; USE wordpress_db; SHOW TABLES;"
> ```
> You should see WordPress tables like `wp_posts`, `wp_users`, `wp_options`, etc.

### About Volumes

**Q: How do volumes work?**

> We use two named Docker volumes: `mariadb_data` for the database and `wordpress_data` for WordPress files. They are defined in `docker-compose.yml` with `driver_opts` that point to `/home/hasaliho/data/` on the host. Named volumes persist independently of containers — deleting a container does not delete the volume. This is why data survives reboots.

### About Persistence

**Q: What happens if you reboot?**

> After reboot, the volumes still contain the data. Running `make` rebuilds and starts the containers, which mount the same volumes. MariaDB finds its existing database files, WordPress finds its existing files. No data is lost.

### About Secrets

**Q: How are passwords handled?**

> All passwords are stored in Docker secrets (`secrets/*.txt` files). They are mounted as files inside containers at `/run/secrets/`. The setup scripts read passwords with `cat /run/secrets/<name>`. No passwords appear in Dockerfiles, docker-compose.yml, or .env. The `secrets/` folder is gitignored.

---

## Configuration modification (NEW requirement)

The evaluator will ask you to modify a service's configuration during the defense. This is new — be prepared.

### What they might ask

- Change NGINX to listen on a different port (e.g., 8443 instead of 443)
- Change MariaDB to listen on a different port (e.g., 3307 instead of 3306)
- Change PHP-FPM to listen on a different port (e.g., 9001 instead of 9000)
- Change the WordPress site title
- Change the domain name

### How to handle each

#### Change NGINX port

1. Edit `srcs/requirements/nginx/conf/default.conf`:
   ```nginx
   listen 8443 ssl http2;
   ```
2. Edit `srcs/docker-compose.yml` nginx ports:
   ```yaml
   ports:
     - "8443:8443"
   ```
3. Rebuild:
   ```bash
   make re
   ```
4. Verify: `https://hasaliho.42.fr:8443`

#### Change MariaDB port

1. Edit `srcs/requirements/mariadb/conf/50-server.cnf`:
   ```ini
   port = 3307
   ```
2. Edit `srcs/docker-compose.yml` mariadb environment:
   ```yaml
   environment:
     - SQL_PORT=3307
   ```
3. Rebuild:
   ```bash
   make re
   ```

#### Change PHP-FPM port

1. Edit `srcs/requirements/wordpress/conf/www.conf`:
   ```ini
   listen = 9001
   ```
2. Edit `srcs/requirements/nginx/conf/default.conf`:
   ```nginx
   fastcgi_pass wordpress:9001;
   ```
3. Rebuild:
   ```bash
   make re
   ```

#### Change WordPress site title

1. Edit `srcs/.env`:
   ```
   WP_TITLE=New Title
   ```
2. Since WordPress is already installed, you need to update it:
   ```bash
   docker exec wordpress wp option update blogname "New Title" --allow-root
   ```
3. Or rebuild completely:
   ```bash
   make re
   ```

### General approach for any modification

1. Identify which files need to change
2. Edit the files
3. Run `make re` (full rebuild) or `make down && make up` (restart only)
4. Verify the change works
5. Explain what you changed and why

---

## What the evaluator checks (in order)

| Step | What they check | What you do |
|------|----------------|-------------|
| 1 | Git clone works | Have your repo URL ready |
| 2 | Clean slate | They run the cleanup command |
| 3 | Read docker-compose.yml | No `network: host`, no `links:`, has `networks:` |
| 4 | Read Makefile/scripts | No `--link` |
| 5 | Read Dockerfiles | No `tail -f`, no background commands |
| 6 | Base image | Must be `debian:X.X.X` or `alpine:X.X.X` |
| 7 | Run `make` | Everything builds and starts |
| 8 | Explain Docker/Compose | Give the explanations above |
| 9 | README.md check | Present, first line italicized, required sections |
| 10 | USER_DOC.md + DEV_DOC.md | Present and not empty |
| 11 | NGINX port 443 only | Open `https://login.42.fr`, port 80 fails |
| 12 | TLS certificate | Self-signed is OK |
| 13 | WordPress loads | Not the installation page |
| 14 | Dockerfiles exist | One per service, not empty |
| 15 | No ready-made images | You wrote your own Dockerfiles |
| 16 | Base image correct | `debian:bookworm` |
| 17 | Image names match | `nginx:inception`, `wordpress:inception`, `mariadb:inception` |
| 18 | Containers healthy | `docker compose ps` shows Up + healthy |
| 19 | Docker network exists | `docker network ls` |
| 20 | Explain Docker network | Give the explanation above |
| 21 | NGINX Dockerfile exists | Check |
| 22 | NGINX container running | `docker compose ps` |
| 23 | Port 80 blocked | Verify |
| 24 | WordPress site loads | Verify |
| 25 | TLS v1.2/v1.3 | Demonstrate |
| 26 | WordPress Dockerfile | No NGINX inside |
| 27 | WordPress volume | `/home/login/data/` path |
| 28 | Can add comment | Login as regular user, comment |
| 29 | Admin login | Username has no "admin" |
| 30 | Edit a page | Edit in admin, verify on site |
| 31 | MariaDB Dockerfile | No NGINX inside |
| 32 | MariaDB volume | `/home/login/data/` path |
| 33 | Explain DB login | Give the commands above |
| 34 | Database not empty | Show tables |
| 35 | Reboot + make | Everything still works |
| 36 | **Configuration modification** | **Change a port/config, rebuild, verify** |

---

## Quick reference commands

```bash
# Show containers
docker compose -f srcs/docker-compose.yml ps

# Show volumes
docker volume ls
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data

# Show network
docker network ls

# Check TLS
echo | openssl s_client -connect localhost:443 2>/dev/null | grep "Protocol"

# List WordPress users
docker exec wordpress wp user list --allow-root

# Check database
docker exec mariadb mysql -u root -p$(cat secrets/db_root_password) -e "USE wordpress_db; SHOW TABLES;"

# View logs
docker logs nginx 2>&1 | tail -10
docker logs wordpress 2>&1 | tail -10
docker logs mariadb 2>&1 | tail -10

# Full rebuild
make re
```
