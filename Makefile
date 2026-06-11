# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: yourlogin <yourlogin@student.42.fr>         +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/06/11 17:20:00 by yourlogin         #+#    #+#              #
#    Updated: 2026/06/11 20:50:00 by yourlogin         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

# Run on the Debian VM after installing Docker on the VM.
# The directory containing this Makefile is the project root (must contain secrets/ + srcs/).

DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))

COMPOSE_FILE := $(DIR)/srcs/docker-compose.yml
SECRETS_DIR  := $(DIR)/secrets

SECRET_DB_ROOT  := $(SECRETS_DIR)/db_root_password.txt
SECRET_DB_USER  := $(SECRETS_DIR)/ftp_password.txt
SECRET_WP_ADMIN := $(SECRETS_DIR)/credentials.txt

REQUIRED_SECRETS := $(SECRET_DB_ROOT) $(SECRET_DB_USER) $(SECRET_WP_ADMIN)

# Modern docker compose plugin (preferred) or legacy binary.
ifeq ($(shell command -v docker-compose >/dev/null 2>&1 && echo yes),yes)
	DOCKER_COMPOSE   := docker-compose -f "$(COMPOSE_FILE)"
	COMPOSE_FRONTEND := docker-compose
else
	DOCKER_COMPOSE   := docker compose -f "$(COMPOSE_FILE)"
	COMPOSE_FRONTEND := docker
endif

define REQUIRE_DOCKER
	@if ! command -v $(COMPOSE_FRONTEND) >/dev/null 2>&1; then \
		echo >&2 ""; \
		echo >&2 "ERROR: '$(COMPOSE_FRONTEND)' not found in PATH on the VM."; \
		echo >&2 "Install Docker + Compose on this Debian VM, add yourself to the docker group, then:"; \
		echo >&2 "    newgrp docker"; \
		echo >&2 "Then retry."; \
		echo >&2 ""; \
		exit 1; \
	fi
endef

define CHECK_SECRETS
	@echo "==> Checking secrets"
	@echo "    cwd                     : $$(pwd)"
	@echo "    project root (DIR)      : $(DIR)"
	@echo "    SECRETS_DIR             : $(SECRETS_DIR)"
	@echo ""
	@ls -la "$(SECRETS_DIR)" 2>&1 | cat || true
	@echo ""
	@MISSING=0; \
	for f in $(REQUIRED_SECRETS); do \
		if [ ! -f "$$f" ]; then \
			echo >&2 "ERROR: Missing secret: $$f"; MISSING=1; \
		elif [ ! -s "$$f" ]; then \
			echo >&2 "ERROR: Secret empty: $$f"; MISSING=1; \
		elif [ ! -r "$$f" ]; then \
			echo >&2 "ERROR: Secret unreadable by current user: $$f (check 755/644 on VM share)"; MISSING=1; \
		else \
			echo "    OK : $$f"; \
		fi; \
	done; \
	if [ $$MISSING -eq 1 ]; then \
		echo >&2 ""; \
		echo >&2 "Fix command (run on the VM in the directory with the Makefile):"; \
		echo >&2 "    sudo chmod 755 \"$(SECRETS_DIR)\""; \
		echo >&2 "    sudo chmod 644 \"$(SECRETS_DIR)\"/*.txt"; \
		echo >&2 "    make"; \
		echo >&2 ""; \
		exit 1; \
	fi
endef

all: build up

build:
	$(REQUIRE_DOCKER)
	$(CHECK_SECRETS)
	$(DOCKER_COMPOSE) build

up:
	$(REQUIRE_DOCKER)
	$(CHECK_SECRETS)
	$(DOCKER_COMPOSE) up -d

down:
	$(REQUIRE_DOCKER)
	$(DOCKER_COMPOSE) down

stop:
	$(REQUIRE_DOCKER)
	$(DOCKER_COMPOSE) stop

start:
	$(REQUIRE_DOCKER)
	$(DOCKER_COMPOSE) start

restart: stop start

logs:
	$(REQUIRE_DOCKER)
	$(DOCKER_COMPOSE) logs -f

clean:
	$(REQUIRE_DOCKER)
	$(DOCKER_COMPOSE) down -v --remove-orphans || true

fclean: clean
	@command -v docker >/dev/null 2>&1 && docker system prune -af --volumes 2>/dev/null || true
	@echo "Pruned unused Docker objects."

re: fclean all

info:
	@echo "=== VM debug ==="
	@echo "cwd  : $$(pwd)"
	@echo "DIR  : $(DIR)"
	@echo "SECRETS_DIR : $(SECRETS_DIR)"
	@ls -ld "$(SECRETS_DIR)" 2>/dev/null && ls -l "$(SECRETS_DIR)" 2>/dev/null || echo "secrets dir problem"
	@command -v docker >/dev/null 2>&1 && docker --version || echo "no docker"
	@command -v $(COMPOSE_FRONTEND) >/dev/null 2>&1 && echo "compose: yes" || echo "compose: no"

.PHONY: all build up down stop start restart logs clean fclean re info
