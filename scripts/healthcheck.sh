#!/usr/bin/env bash
# healthcheck.sh — quick CLI diagnostic sweep across all project containers.
# Run this whenever something "seems off" before digging into logs manually.

set -uo pipefail
cd "$(dirname "$0")/.."

CONTAINERS=(dp-frontend dp-backend dp-redis)

echo "=== Container status ==="
docker compose ps
echo ""

echo "=== Health status per container ==="
for c in "${CONTAINERS[@]}"; do
  if docker inspect "$c" >/dev/null 2>&1; then
    status=$(docker inspect --format '{{.State.Status}}' "$c")
    health=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}' "$c")
    restarts=$(docker inspect --format '{{.RestartCount}}' "$c")
    printf "%-14s status=%-10s health=%-10s restarts=%s\n" "$c" "$status" "$health" "$restarts"
  else
    printf "%-14s NOT FOUND (not running?)\n" "$c"
  fi
done
echo ""

echo "=== Resource usage (live snapshot) ==="
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}"
echo ""

echo "=== Last 15 log lines per container (look here first on failure) ==="
for c in "${CONTAINERS[@]}"; do
  if docker inspect "$c" >/dev/null 2>&1; then
    echo "--- $c ---"
    docker logs --tail 15 "$c" 2>&1
    echo ""
  fi
done

echo "=== API health endpoint (direct check) ==="
curl -fsS http://localhost:8080/api/health && echo "" || echo "!! /api/health request failed — is the frontend proxy or backend down?"
