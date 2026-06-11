# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: yourlogin <yourlogin@student.42.fr>         +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/06/11 17:20:00 by yourlogin         #+#    #+#              #
#    Updated: 2026/06/11 18:20:00 by yourlogin         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

NAME			= inception

COMPOSE_FILE	= srcs/docker-compose.yml

# --------------------------------------------------------------------------
# Compose command selection
# Try legacy "docker-compose" (standalone) first if present in PATH,
# otherwise fall back to the modern plugin "docker compose".
# You can always override from CLI:  make DOCKER_COMPOSE="docker-compose -f ..."
# --------------------------------------------------------------------------
ifeq ($(shell command -v docker-compose >/dev/null 2>&1 && echo y),y)
	DOCKER_COMPOSE = docker-compose -f $(COMPOSE_FILE)
else
	DOCKER_COMPOSE = docker compose -f $(COMPOSE_FILE)
endif

# --------------------------------------------------------------------------
# CRITICAL 42-SPECIFIC GUARD
#
# This project is built and run with Docker on the **Mac host** (Docker Desktop).
#
# At 42, the folder is usually shared with the school VM under paths like:
#     /media/share/<project>
#     /goinfre/<user>/<project>
#     etc.
#
# When a student does this on the VM:
#     hasaliho@hasaliho:/media/share$ make
#
# ...the VM has no "docker" binary, leading to the dreaded:
#     make: docker: No such file or directory
#     make: *** [Makefile:xx: build] Error 127
#
# We protect against that with TWO layers:
#   1. Parse-time check using $(shell) + $(error)  → stops make very early.
#   2. Per-recipe runtime check via $(REQUIRE_DOCKER) macro.
#
# If either triggers, we print a clear message instead of letting the shell
# try to execute a non-existent "docker" command.
# --------------------------------------------------------------------------

# Parse-time hard stop (best case)
ifeq ($(shell command -v docker >/dev/null 2>&1 && echo y),)
$(error Docker CLI not found in PATH. \
You appear to be on a 42 VM (e.g. hasaliho@...:/media/share). \
Docker runs only on your Mac via Docker Desktop. \
Run 'make' from a terminal on the Mac host instead.)
endif

# Runtime guard used at the start of every recipe that needs Docker
define REQUIRE_DOCKER
	@command -v docker >/dev/null 2>&1 || { \
		echo >&2 ""; \
		echo >&2 "Error: 'docker' command not found in PATH."; \
		echo >&2 ""; \
		echo >&2 "You are probably inside the 42 VM (e.g. hasaliho@hasaliho:/media/share)."; \
		echo >&2 "Docker Desktop (and the 'docker' CLI) only exist on the Mac host."; \
		echo >&2 ""; \
		echo >&2 "Fix: open a terminal on your Mac (where Docker Desktop is running)"; \
		echo >&2 "     and run 'make' from the project directory there."; \
		echo >&2 ""; \
		exit 1; \
	}
endef

# ---------------------------
# Standard targets
# ---------------------------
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
	@echo "Down with volumes/orphans done (if docker was present)."

fclean: clean
	@command -v docker >/dev/null 2>&1 && docker system prune -af --volumes 2>/dev/null || true
	@echo "Docker prune completed (if docker CLI was available on this machine)."

re: fclean all

.PHONY: all build up down stop start restart logs clean fclean re
