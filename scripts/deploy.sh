#!/usr/bin/env bash
# deploy.sh — build fresh images and roll out the stack with zero manual steps.
# Usage: ./scripts/deploy.sh [monitoring]

set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> Pulling base images and building app images..."
docker compose build

echo "==> Starting core stack (frontend, backend, redis)..."
docker compose up -d

if [[ "${1:-}" == "monitoring" ]]; then
  echo "==> Starting monitoring stack (Prometheus, Grafana, cAdvisor, node-exporter)..."
  docker compose --profile monitoring up -d
fi

echo "==> Waiting for containers to report healthy..."
for i in $(seq 1 20); do
  unhealthy=$(docker compose ps --format json 2>/dev/null | grep -c '"Health":"unhealthy"' || true)
  starting=$(docker compose ps --format json 2>/dev/null | grep -c '"Health":"starting"' || true)
  if [[ "$unhealthy" == "0" && "$starting" == "0" ]]; then
    echo "All containers healthy."
    break
  fi
  sleep 3
done

echo "==> Current status:"
docker compose ps

echo ""
echo "Frontend:    http://localhost:8080"
echo "Backend API: http://localhost:8080/api/status"
if [[ "${1:-}" == "monitoring" ]]; then
  echo "Prometheus:  http://localhost:9090"
  echo "Grafana:     http://localhost:3001 (admin/admin by default)"
fi
