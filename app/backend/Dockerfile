# ---------- Stage 1: install dependencies ----------
FROM node:20-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json* ./
# Use npm ci for reproducible, lockfile-exact installs; fall back to
# npm install only if no lockfile exists yet.
RUN if [ -f package-lock.json ]; then npm ci --omit=dev; else npm install --omit=dev; fi

# ---------- Stage 2: runtime image ----------
FROM node:20-alpine AS runtime

# Metadata (visible via `docker inspect`)
LABEL org.opencontainers.image.title="docker-project-backend" \
      org.opencontainers.image.description="Node.js API backend for the Advanced Docker Deployment project" \
      org.opencontainers.image.licenses="MIT"

# Security: run as a non-root, unprivileged user instead of the default root.
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# curl is needed for the HEALTHCHECK below
RUN apk add --no-cache curl

WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY server.js ./
COPY src ./src

ENV NODE_ENV=production \
    PORT=3000

USER appuser

EXPOSE 3000

# Docker-native health check: marks the container "unhealthy" in
# `docker ps` / `docker inspect` if the app or its Redis dependency dies.
HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:3000/api/health || exit 1

CMD ["node", "server.js"]
