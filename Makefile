# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: yourlogin <yourlogin@student.42.fr>         +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/06/11 17:20:00 by yourlogin         #+#    #+#              #
#    Updated: 2026/06/11 18:00:00 by yourlogin         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

NAME			= inception

COMPOSE_FILE	= srcs/docker-compose.yml

# Prefer legacy docker-compose (python) if available, otherwise use docker compose (plugin)
ifeq ($(shell command -v docker-compose >/dev/null 2>&1 && echo y),y)
	DOCKER_COMPOSE = docker-compose -f $(COMPOSE_FILE)
else
	DOCKER_COMPOSE = docker compose -f $(COMPOSE_FILE)
endif

# Detect docker command (important for 42 VM setups where Docker lives on the host Mac)
ifeq ($(shell command -v docker >/dev/null 2>&1 && echo y),)
$(error Docker command not found in PATH. \
Run 'make' on the machine that has Docker installed (usually your Mac host with Docker Desktop). \
If you are inside the school VM at /media/share, 'make' must be executed from the host side.)
endif

all: build up

build:
	$(DOCKER_COMPOSE) build

up:
	$(DOCKER_COMPOSE) up -d

down:
	$(DOCKER_COMPOSE) down

stop:
	$(DOCKER_COMPOSE) stop

start:
	$(DOCKER_COMPOSE) start

restart: stop start

logs:
	$(DOCKER_COMPOSE) logs -f

clean: down
	$(DOCKER_COMPOSE) down -v --remove-orphans || true

fclean: clean
	docker system prune -af --volumes 2>/dev/null || true
	@echo "Pruned all unused containers, images, networks and volumes."

re: fclean all

.PHONY: all build up down stop start restart logs clean fclean re
