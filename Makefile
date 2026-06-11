# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: yourlogin <yourlogin@student.42.fr>         +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/06/11 17:20:00 by yourlogin         #+#    #+#              #
#    Updated: 2026/06/11 18:30:00 by yourlogin         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

COMPOSE_FILE	= srcs/docker-compose.yml

# ------------------------------------------------------------------
# Compose frontend selection + mandatory early check for 42 VM usage
#
# The project must be built on the Mac host (Docker Desktop).
# When people cd to the shared folder inside the 42 VM and run make:
#     hasaliho@hasaliho:/media/share$ make
# they get:
#     make: docker: No such file or directory
#     make: *** [Makefile:22: build] Error 127
#
# We detect upfront (at Makefile parse time) whether we have a working
# docker-compose frontend on *this* machine.
#
# If we don't (normal case on the VM), we abort with $(error) immediately,
# before make even tries to run any recipe lines. This prevents the shell
# from ever seeing "docker ..." and producing the ugly error above.
# ------------------------------------------------------------------

# 1. Can we use legacy standalone docker-compose?
ifeq ($(shell command -v docker-compose >/dev/null 2>&1 && echo yes),yes)
	DOCKER_COMPOSE = docker-compose -f $(COMPOSE_FILE)
	COMPOSE_FRONTEND = docker-compose
else
# 2. Can we use the modern "docker compose" plugin? (requires the docker CLI)
ifeq ($(shell command -v docker >/dev/null 2>&1 && echo yes),yes)
	DOCKER_COMPOSE = docker compose -f $(COMPOSE_FILE)
	COMPOSE_FRONTEND = docker
else
# 3. Nothing available -> we will force a parse error below
	DOCKER_COMPOSE = false
	COMPOSE_FRONTEND = none
endif
endif

# Hard stop at parse time if no usable frontend was found.
# This is the important line that replaces "Error 127" with a clear message.
ifeq ($(COMPOSE_FRONTEND),none)
$(error No docker or docker-compose command found in PATH. \
You are probably running this inside the 42 VM (e.g. hasaliho@hasaliho:/media/share). \
Docker Desktop only exists on your Mac host. Run 'make' from a terminal on the Mac \
(where Docker Desktop is started) instead of inside the VM mount point.)
endif

# Optional runtime safety net (defense in depth) for every recipe.
# If for some reason the parse check was bypassed, this will still catch it.
define CHECK_DOCKER
	@command -v $(COMPOSE_FRONTEND) >/dev/null 2>&1 || { \
		echo >&2 ""; \
		echo >&2 "Error: '$(COMPOSE_FRONTEND)' not found in PATH."; \
		echo >&2 ""; \
		echo >&2 "You appear to be on the 42 VM (e.g. /media/share)."; \
		echo >&2 "Run 'make' on the Mac host where Docker Desktop is installed."; \
		echo >&2 ""; \
		exit 1; \
	}
endef

# -----------------
# Targets
# -----------------
all: build up

build:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) build

up:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) up -d

down:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) down

stop:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) stop

start:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) start

restart: stop start

logs:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) logs -f

clean:
	$(CHECK_DOCKER)
	$(DOCKER_COMPOSE) down -v --remove-orphans || true

fclean: clean
	@command -v docker >/dev/null 2>&1 && docker system prune -af --volumes 2>/dev/null || true
	@echo "Pruned unused Docker objects (if the docker CLI is present)."

re: fclean all

.PHONY: all build up down stop start restart logs clean fclean re
