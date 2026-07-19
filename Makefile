.PHONY: up down build logs ps health monitoring-up monitoring-down clean restart backup

## Start the core app stack (frontend + backend + redis)
up:
	docker compose up -d --build

## Stop and remove the core app stack (keeps volumes)
down:
	docker compose down

## Rebuild images without cache
build:
	docker compose build --no-cache

## Tail logs for all running services
logs:
	docker compose logs -f --tail=100

## Show container status, health, and port mappings
ps:
	docker compose ps

## Print health-check status for every container
health:
	@docker inspect --format '{{.Name}}: {{.State.Health.Status}}' dp-frontend dp-backend dp-redis 2>/dev/null || true

## Start the monitoring stack (Prometheus, Grafana, cAdvisor, node-exporter)
monitoring-up:
	docker compose --profile monitoring up -d

monitoring-down:
	docker compose --profile monitoring down

## Restart a single service, e.g. `make restart svc=backend`
restart:
	docker compose restart $(svc)

## Remove containers, networks, AND volumes (destructive)
clean:
	docker compose down -v --remove-orphans

## Back up the Redis data volume to ./backups/
backup:
	bash scripts/backup.sh
