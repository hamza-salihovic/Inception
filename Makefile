# Project root directory
DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))

# Compose file location
COMPOSE_FILE := $(DIR)/srcs/docker-compose.yml

# Read variables from .env (falls back to defaults if .env doesn't exist yet)
DATA_DIR := $(shell grep '^DATA_DIR=' $(DIR)/srcs/.env 2>/dev/null | cut -d= -f2 || echo "/home/$(shell echo $$USER)/data")
DOMAIN := $(shell grep '^DOMAIN_NAME=' $(DIR)/srcs/.env 2>/dev/null | cut -d= -f2 || echo "$(shell echo $$USER).42.fr")

# Docker compose command (prefer modern plugin)
DOCKER_COMPOSE := docker compose -f "$(COMPOSE_FILE)"

# Required variables in .env
REQUIRED_ENV_VARS := DOMAIN_NAME WP_TITLE WP_ADMIN_USER WP_ADMIN_EMAIL WP_USER WP_USER_EMAIL SQL_DATABASE SQL_USER SQL_HOST DATA_DIR NGINX_PORT PHP_FPM_PORT MARIADB_PORT

# Required secret files
REQUIRED_SECRETS := db_root_password.txt db_password.txt credentials.txt wp_user_password.txt

# Colors for output
GREEN := \033[0;32m
RED := \033[0;31m
NC := \033[0m

.PHONY: all build up down stop start restart logs clean fclean re hosts check

## Build and start all services
all: check hosts build up

## Validate .env and secrets
check:
	@if [ ! -f "$(DIR)/srcs/.env" ]; then \
		echo "$(RED)ERROR: srcs/.env not found. Run ./setup.sh first.$(NC)"; \
		exit 1; \
	fi
	@for var in $(REQUIRED_ENV_VARS); do \
		if ! grep -q "^$$var=" "$(DIR)/srcs/.env"; then \
			echo "$(RED)ERROR: Missing '$$var' in srcs/.env. Run ./setup.sh first.$(NC)"; \
			exit 1; \
		fi; \
	done
	@for f in $(REQUIRED_SECRETS); do \
		if [ ! -f "$(DIR)/secrets/$$f" ]; then \
			echo "$(RED)ERROR: secrets/$$f not found. Run ./setup.sh first.$(NC)"; \
			exit 1; \
		fi; \
	done
	@echo "$(GREEN)Config and secrets verified.$(NC)"

## Add domain to /etc/hosts (idempotent — skips if strict entry exists)
hosts:
	@grep -E -q "^127\.0\.0\.1[[:space:]]+$(DOMAIN)([[:space:]]|$$)" /etc/hosts 2>/dev/null || \
		(echo "$(GREEN)Adding $(DOMAIN) to /etc/hosts...$(NC)" && \
		echo "127.0.0.1 $(DOMAIN)" | sudo tee -a /etc/hosts > /dev/null)

## Build Docker images
build:
	@echo "$(GREEN)Building Docker images...$(NC)"
	@mkdir -p $(DATA_DIR)/mariadb $(DATA_DIR)/wordpress
	$(DOCKER_COMPOSE) build

## Start all services
up:
	@echo "$(GREEN)Starting services...$(NC)"
	$(DOCKER_COMPOSE) up -d

## Stop all services
down:
	@echo "$(RED)Stopping services...$(NC)"
	$(DOCKER_COMPOSE) down

## Stop services without removing containers
stop:
	@echo "$(RED)Stopping services...$(NC)"
	$(DOCKER_COMPOSE) stop

## Start stopped services
start:
	@echo "$(GREEN)Starting services...$(NC)"
	$(DOCKER_COMPOSE) start

## Restart all services
restart: stop start

## Show service logs
logs:
	$(DOCKER_COMPOSE) logs -f

## Stop services and remove volumes
clean:
	@echo "$(RED)Cleaning up...$(NC)"
	$(DOCKER_COMPOSE) down -v --remove-orphans || true

## Full clean: remove all Docker artifacts
fclean: clean
	@echo "$(RED)Removing all Docker artifacts...$(NC)"
	@docker system prune -af --volumes 2>/dev/null || true
	@sudo rm -rf $(DATA_DIR)
	@echo "$(GREEN)Cleanup complete.$(NC)"

## Rebuild everything from scratch
re: fclean all
