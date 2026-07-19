#!/usr/bin/env bash
# backup.sh — snapshot the Redis data volume to a timestamped tarball on
# the host, demonstrating a real backup/restore workflow for a stateful
# container (a common "best practices" requirement beyond the basics).

set -euo pipefail
cd "$(dirname "$0")/.."

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
BACKUP_DIR="./backups"
BACKUP_FILE="redis-backup-${TIMESTAMP}.tar.gz"

mkdir -p "$BACKUP_DIR"

echo "==> Forcing a Redis save (BGSAVE) before backup..."
docker exec dp-redis redis-cli BGSAVE
sleep 2

echo "==> Archiving the redis-data volume..."
docker run --rm \
  -v docker-webapp-project_redis-data:/data:ro \
  -v "$(pwd)/${BACKUP_DIR}":/backup \
  alpine tar czf "/backup/${BACKUP_FILE}" -C /data .

echo "==> Backup written to ${BACKUP_DIR}/${BACKUP_FILE}"
echo ""
echo "To restore into a fresh volume:"
echo "  docker run --rm -v docker-webapp-project_redis-data:/data -v \$(pwd)/${BACKUP_DIR}:/backup alpine \\"
echo "    sh -c 'rm -rf /data/* && tar xzf /backup/${BACKUP_FILE} -C /data'"
