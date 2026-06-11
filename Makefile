# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: yourlogin <yourlogin@student.42.fr>         +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/06/11 17:20:00 by yourlogin         #+#    #+#              #
#    Updated: 2026/06/11 17:20:00 by yourlogin         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

NAME			= inception

COMPOSE_FILE	= srcs/docker-compose.yml

DOCKER_COMPOSE	= docker compose -f $(COMPOSE_FILE)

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
