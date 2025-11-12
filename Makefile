#!/bin/bash

UID = $(shell id -u)
APPNAME=
DOCKER_BE = ${APPNAME}-app
export APPNAME

help: ## Show this help message
	@echo '${APPNAME} usage: make [target]'
	@grep -E '^(.+):\s##\s(.+)' ${MAKEFILE_LIST} | column -t -c 2 -s ':#'

build: ## Rebuilds all the containers
	USERID=${UID} docker-compose build

up: ## Up the containers
	docker network create ${APPNAME}-network || true
	USERID=${UID} docker-compose up -d

stop: ## Stop the containers
	USERID=${UID} docker-compose stop

rebuild: ## Restart the containers
	$(MAKE) stop && $(MAKE) build

bash: ## bash into the be container
	USERID=${UID} docker exec -it --user ${UID} ${DOCKER_BE} bash

bash-root: ## bash into the be container root mode
	docker exec -it ${DOCKER_BE} bash

composer-install: ## Installs composer dependencies
	USERID=${UID} docker exec --user ${UID} ${DOCKER_BE} composer install --no-interaction
