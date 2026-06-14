# Inception — Pre-Evaluation Checklist

Run through every item before your evaluation starts.

---

## Setup

- [ ] Clone repo into an empty folder on the VM
- [ ] Create all 4 secrets files in `secrets/`
- [ ] Verify `.env` exists in `srcs/` with correct domain (`hasaliho.42.fr`)
- [ ] Run `docker stop $(docker ps -qa); docker rm $(docker ps -qa); docker rmi -f $(docker images -qa); docker volume rm $(docker volume ls -q); docker network rm $(docker network ls -q) 2>/dev/null` to start clean
- [ ] Run `make`

## Containers

- [ ] `docker compose -f srcs/docker-compose.yml ps` — all 3 containers show "Up"
- [ ] All 3 containers show "healthy" status
- [ ] No containers are in a restart loop (`Restarting` status)
- [ ] Each container has its own Dockerfile (not empty)
- [ ] No `FROM` uses `:latest` tag
- [ ] All images built from `debian:bookworm` (or your chosen base)
- [ ] Image names match service names: `nginx:inception`, `wordpress:inception`, `mariadb:inception`

## Dockerfiles

- [ ] NGINX Dockerfile has no WordPress or MariaDB
- [ ] WordPress Dockerfile has no NGINX
- [ ] MariaDB Dockerfile has no NGINX
- [ ] No `tail -f` or infinite loops in any Dockerfile or script
- [ ] No `bash` or `sh` used as entrypoint without a script
- [ ] No passwords hardcoded in any Dockerfile
- [ ] No `--link` in any Dockerfile or script

## docker-compose.yml

- [ ] No `network: host` anywhere
- [ ] No `links:` anywhere
- [ ] `networks:` section exists with a custom network
- [ ] `restart: unless-stopped` on all services
- [ ] NGINX only exposes port 443 (`ports: "443:443"`)
- [ ] WordPress and MariaDB have no exposed ports
- [ ] Two named volumes defined
- [ ] Secrets section references files in `secrets/`

## NGINX + TLS

- [ ] `https://hasaliho.42.fr` loads in browser (accept cert warning)
- [ ] `http://hasaliho.42.fr` does NOT load (port 80 blocked)
- [ ] `echo | openssl s_client -connect localhost:443 2>/dev/null | grep "Protocol"` shows TLSv1.2 or TLSv1.3
- [ ] WordPress site is displayed (not the WordPress installation page)
- [ ] SSL certificate is self-signed (expected)

## WordPress

- [ ] WordPress site loads fully at `https://hasaliho.42.fr`
- [ ] WordPress installation page is NOT shown
- [ ] Can log in at `https://hasaliho.42.fr/wp-admin`
- [ ] Admin username does NOT contain "admin" or "Admin" (ours: `wp_boss`)
- [ ] Two users exist: admin (`wp_boss`) and regular (`wp_author`)
- [ ] Can add a comment using the regular user
- [ ] Can edit a page from the admin dashboard and see the change on the site

## MariaDB

- [ ] `docker exec mariadb mysql -u root -p<root_password> -e "SHOW DATABASES;"` shows `wordpress_db`
- [ ] Database is not empty (has WordPress tables)
- [ ] Can explain how to log into the database during eval

## Volumes and Persistence

- [ ] `docker volume ls` shows two volumes
- [ ] `docker volume inspect <mariadb_volume>` shows device path under `/home/hasaliho/data/`
- [ ] `docker volume inspect <wordpress_volume>` shows device path under `/home/hasaliho/data/`
- [ ] Edit a page or post in WordPress before this test
- [ ] Run `sudo reboot`
- [ ] After reboot, run `make`
- [ ] All containers come back up healthy
- [ ] WordPress site still loads
- [ ] The page/post edit from before reboot is still there

## Makefile

- [ ] `make` builds and starts everything
- [ ] `make down` stops and removes containers
- [ ] `make clean` removes containers and volumes
- [ ] `make re` does a full rebuild from scratch
- [ ] Domain is added to `/etc/hosts` automatically

## Networking

- [ ] `docker network ls` shows the `inception` (or `srcs_inception`) network
- [ ] Can explain what a Docker network is during eval
- [ ] MariaDB is NOT accessible from outside Docker
- [ ] Containers can reach each other by service name

## Documentation

- [ ] `README.md` exists at root
- [ ] `USER_DOC.md` exists at root
- [ ] `DEV_DOC.md` exists at root
- [ ] All docs are readable (`644` permissions)

## Secrets / Security

- [ ] No passwords in any Dockerfile
- [ ] No passwords in `docker-compose.yml`
- [ ] No passwords in `.env`
- [ ] `secrets/*.txt` files are gitignored
- [ ] All credentials come from Docker secrets (`/run/secrets/`)

## Quick Commands Reference

```bash
# Check containers
docker compose -f srcs/docker-compose.yml ps

# Check volumes
docker volume ls
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data

# Check network
docker network ls

# Check TLS
echo | openssl s_client -connect localhost:443 2>/dev/null | grep "Protocol"

# Check WordPress users
docker exec wordpress wp user list --allow-root

# Check database
docker exec mariadb mysql -u root -p$(cat secrets/db_root_password) -e "SHOW DATABASES;"

# View logs
docker logs nginx
docker logs wordpress
docker logs mariadb

# Nuclear option (start completely fresh)
docker stop $(docker ps -qa); docker rm $(docker ps -qa); docker rmi -f $(docker images -qa); docker volume rm $(docker volume ls -q); docker network rm $(docker network ls -q) 2>/dev/null
make
```

## Configuration Modification (NEW)

- [ ] Know how to change NGINX port (edit `default.conf` + `docker-compose.yml` ports)
- [ ] Know how to change MariaDB port (edit `50-server.cnf`)
- [ ] Know how to change PHP-FPM port (edit `www.conf` + `default.conf` fastcgi_pass)
- [ ] Know how to change WordPress site title (edit `.env` or `wp option update`)
- [ ] Know that `make re` rebuilds everything from scratch
- [ ] Know that `make down && make up` restarts without rebuilding
