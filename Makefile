.PHONY: build up down logs restart clean push deploy

DOCKERHUB_USER ?= hk59775634

# 统一走 deploy.sh
deploy:
	sudo bash deploy.sh --tune-kernel

build:
	docker compose build

push: build
	docker push $(DOCKERHUB_USER)/dns-split-mosdns:latest
	docker push $(DOCKERHUB_USER)/dns-split-adguardhome:latest

up:
	sudo bash deploy.sh

down:
	sudo bash deploy.sh --down

logs:
	docker compose logs -f

restart:
	docker compose restart

clean:
	docker compose down -v

reconfig:
	sudo bash deploy.sh --force-config
