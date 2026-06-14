# Inception — VM Preparation Plan

Step-by-step guide to go from a fresh campus Debian VM to a ready-to-evaluate project.

---

## Phase 1: Base system setup

```bash
# Update system
sudo apt-get update && sudo apt-get upgrade -y

# Install Docker
sudo apt-get install -y docker.io
sudo systemctl enable docker
sudo systemctl start docker

# Add yourself to docker group
sudo usermod -aG docker $USER
newgrp docker

# Verify Docker works
docker --version
docker ps
```

---

## Phase 2: Clone the project

```bash
# Clone into an empty folder
cd ~
git clone <your-repo-url> inception
cd inception
```

---

## Phase 3: Run setup

```bash
# Run the interactive setup wizard
./setup.sh
```

This creates:
- `srcs/.env` with domain, usernames, database config
- `secrets/` with 4 password files

---

## Phase 4: Build and start

```bash
make
```

This will:
1. Add `hasaliho.42.fr` to `/etc/hosts`
2. Create data directories at `/home/hasaliho/data/`
3. Build all 3 Docker images
4. Start all containers

---

## Phase 5: Verify everything works

### 5.1 — Containers
```bash
docker compose -f srcs/docker-compose.yml ps
```
All 3 should show "Up" and "healthy".

### 5.2 — Website
Open browser → `https://hasaliho.42.fr`
- Should show WordPress site (not installation page)
- Accept the self-signed cert warning

### 5.3 — HTTP blocked
Open browser → `http://hasaliho.42.fr`
- Should fail / not connect

### 5.4 — TLS
```bash
echo | openssl s_client -connect localhost:443 2>/dev/null | grep "Protocol"
```
Should show `TLSv1.2` or `TLSv1.3`.

### 5.5 — WordPress admin
Open browser → `https://hasaliho.42.fr/wp-admin`
- Login with admin credentials from `secrets/credentials.txt`
- Verify 2 users exist (Users menu)

### 5.6 — Volumes
```bash
docker volume ls
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data
```
Both should show device path under `/home/hasaliho/data/`.

### 5.7 — Network
```bash
docker network ls | grep inception
```

---

## Phase 6: Persistence test

```bash
# Edit a page or post in WordPress first, then:
sudo reboot

# After reboot:
cd ~/inception
make

# Verify:
# - All containers healthy
# - WordPress site loads
# - Your edit is still there
```

---

## Phase 7: Final checks before evaluator arrives

Run through `CHECKLIST.md`:
```bash
cat CHECKLIST.md
```

Quick smoke test:
```bash
# All containers up?
docker compose -f srcs/docker-compose.yml ps

# Site works?
curl -k -s -o /dev/null -w "%{http_code}" https://hasaliho.42.fr

# Logs clean?
docker logs mariadb 2>&1 | tail -5
docker logs wordpress 2>&1 | tail -5
docker logs nginx 2>&1 | tail -5
```

---

## Phase 8: During evaluation

### The evaluator will ask you to start clean:
```bash
docker stop $(docker ps -qa)
docker rm $(docker ps -qa)
docker rmi -f $(docker images -qa)
docker volume rm $(docker volume ls -q)
docker network rm $(docker network ls -q) 2>/dev/null
```

Then you run:
```bash
make
```

### Be ready to explain:
1. What Docker is and how it differs from VMs
2. Why you separated services into containers
3. How the Docker network works
4. How volumes provide persistence
5. How TLS is configured
6. How secrets are handled
7. One real problem you faced and how you fixed it

Read `EVAL_GUIDE.md` for the full speaking script and Q&A.

---

## Troubleshooting

If something breaks during prep:

```bash
# Check logs
docker logs mariadb
docker logs wordpress
docker logs nginx

# Nuclear restart
make re

# Check hosts file
cat /etc/hosts | grep hasaliho

# Check secrets exist
ls -la secrets/
```
