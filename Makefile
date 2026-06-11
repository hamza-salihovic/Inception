# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: yourlogin <yourlogin@student.42.fr>         +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/06/11 17:20:00 by yourlogin         #+#    #+#              #
#    Updated: 2026/06/11 18:10:00 by yourlogin         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

NAME			= inception

COMPOSE_FILE	= srcs/docker-compose.yml

# Choose compose frontend:
# - docker-compose (legacy standalone binary) if available in PATH
# - otherwise docker compose (plugin, the modern way)
ifeq ($(shell command -v docker-compose >/dev/null 2>&1 && echo y),y)
	DOCKER_COMPOSE = docker-compose -f $(COMPOSE_FILE)
else
	DOCKER_COMPOSE = docker compose -f $(COMPOSE_FILE)
endif

# ------------------------------------------------------------------------------
# Pre-flight guard: ensure we can even talk to docker before any compose command.
# This is critical for the common 42 Inception workflow:
#   - Docker runs on the Mac host (Docker Desktop)
#   - The project lives in a directory shared with the 42 VM (often /media/share)
#   - Students sometimes accidentally cd there on the VM and type "make"
#
# On the VM there is usually no "docker" binary, leading to the horrible:
#     make: docker: No such file or directory
#     make: *** [Makefile:xx: build] Error 127
#
# We detect this at parse time (best effort) *and* at the very start of every
# recipe that actually needs docker, so we can print a clear message and exit
# cleanly without ever trying to run "docker ...".
# ------------------------------------------------------------------------------

# Parse-time check (works when command -v truly finds nothing during make startup)
ifeq ($(shell command -v docker >/dev/null 2>&1 && echo y),)
  $(error Docker command not found in PATH. \
Run 'make' on the machine that actually has Docker (your Mac with Docker Desktop). \
If you are on the 42 VM at /media/share (or similar mount), you must run 'make' from the Mac host side.)
endif

# Small macro so we don't duplicate the check in every target.
# The leading @ prevents make from echoing the check command itself.
# We use /bin/sh compatible syntax so it works even on the minimal shells at 42.
define REQUIRE_DOCKER
	@command -v docker >/dev/null 2>&1 || { \
		echo >&2 ""; \
		echo >&2 "Error: 'docker' command not found in PATH."; \
		echo >&2 ""; \
		echo >&2 "You are probably inside the 42 VM (e.g. /media/share)."; \
		echo >&2 "Docker runs on your Mac via Docker Desktop."; \
		echo >&2 ""; \
		echo >&2 "Solution: Go back to a terminal on the Mac host"; \
		echo >&2 "          (where Docker Desktop is installed) and run 'make' there."; \
		echo >&2 ""; \
		exit 1; \
	}
endef

all: build up

build:
	$(REQUIRE_DOCKER)
	$(DOCKER_COMPOSE) build

up:
	$(REQUIRE_DOCKER)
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

clean: down
	@echo "Volumes and orphans removed if any."

fclean: clean
	@command -v docker >/dev/null 2>&1 && docker system prune -af --volumes 2>/dev/null || true
	@echo "Pruned all unused containers, images, networks and volumes (if docker was available)."

re: fclean all

.PHONY: all build up down stop start restart logs clean fclean re
