FROM nginx:1.27-alpine

LABEL org.opencontainers.image.title="docker-project-frontend" \
      org.opencontainers.image.description="Nginx static frontend + reverse proxy for the Advanced Docker Deployment project"

# NOTE: build context for this image is the repo root (see docker-compose.yml),
# so paths below are relative to the project root, not this Dockerfile's folder.

# Replace default config with our reverse-proxy + static-site config
COPY nginx/default.conf /etc/nginx/conf.d/default.conf

# Static assets
COPY app/frontend/public /usr/share/nginx/html

# curl for HEALTHCHECK
RUN apk add --no-cache curl

EXPOSE 80

HEALTHCHECK --interval=15s --timeout=5s --start-period=5s --retries=3 \
  CMD curl -f http://localhost/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]
