# Advanced Docker Deployment Project

A production-style, multi-container application demonstrating Docker
containerization fundamentals through to real deployment practices:
container lifecycle management, health checks, monitoring, and
observability — not just a single `docker run`.

**Stack:** Nginx (reverse proxy + static frontend) → Node.js/Express API →
Redis, orchestrated with Docker Compose, with an optional Prometheus +
Grafana + cAdvisor monitoring tier.

📐 **[Full architecture diagram →](docs/ARCHITECTURE.md)**

## Table of contents

- [Why this project](#why-this-project)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Quick start](#quick-start)
- [Project structure](#project-structure)
- [Container lifecycle commands](#container-lifecycle-commands)
- [Health checks & monitoring](#health-checks--monitoring)
- [Troubleshooting](#troubleshooting)
- [Deployment best practices used here](#deployment-best-practices-used-here)
- [Publishing this to your own GitHub](#publishing-this-to-your-own-github)
- [License](#license)

## Why this project

Most "Docker basics" tutorials stop at a single container running a static
site. This project intentionally goes further, so it demonstrates:

| Learning objective | Where it's covered |
|---|---|
| Docker containerization basics | `app/backend/Dockerfile`, `app/frontend/Dockerfile` (multi-stage builds, non-root users, `.dockerignore`) |
| Deploy & manage a web server in containers | Nginx serving the frontend + reverse-proxying to the API |
| Container lifecycle & commands | [Container lifecycle commands](#container-lifecycle-commands), `Makefile`, `scripts/deploy.sh` |
| Monitor container health & troubleshoot | `HEALTHCHECK` in both Dockerfiles, `scripts/healthcheck.sh`, Prometheus/Grafana/cAdvisor stack |
| Deployment best practices | See [Deployment best practices used here](#deployment-best-practices-used-here) |

## Architecture

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full diagram and
request-flow explanation. In short:

```
Browser → Nginx (frontend, :8080) → Node.js API (backend) → Redis
                                            ↓
                        Prometheus ← cAdvisor + node-exporter
                                            ↓
                                        Grafana (:3001)
```

## Prerequisites

- [Docker Engine](https://docs.docker.com/engine/install/) 24+
- Docker Compose v2 (bundled with modern Docker Desktop; on Linux, `docker compose` not `docker-compose`)
- `make` (optional, for the convenience commands) and `curl` (used by scripts)

Verify your setup:

```bash
docker --version
docker compose version
```

## Quick start

```bash
git clone https://github.com/<your-username>/advanced-docker-project.git
cd advanced-docker-project

cp .env.example .env   # then edit values as needed

# Build and start the core app (frontend, backend, redis)
docker compose up -d --build

# Or, with the helper script (also waits for healthy status):
./scripts/deploy.sh
```

Then open:

- **Dashboard:** http://localhost:8080
- **Raw API status:** http://localhost:8080/api/status
- **API health:** http://localhost:8080/api/health

To also bring up the full monitoring stack:

```bash
docker compose --profile monitoring up -d
# or: ./scripts/deploy.sh monitoring
```

- **Prometheus:** http://localhost:9090
- **Grafana:** http://localhost:3001 (default login `admin` / `admin`, or
  whatever you set in `.env` — you'll be prompted to change it on first
  login when running in production mode)

Stop everything:

```bash
docker compose down          # keeps volumes (Redis data, Grafana data)
docker compose down -v       # also deletes volumes
```

## Project structure

```
advanced-docker-project/
├── app/
│   ├── backend/            # Node.js/Express API
│   │   ├── src/routes/     # /api/status, /api/info, /api/health
│   │   ├── server.js
│   │   └── Dockerfile      # multi-stage, non-root, HEALTHCHECK
│   └── frontend/
│       ├── public/         # static dashboard (HTML/CSS/JS)
│       └── Dockerfile      # Nginx image
├── nginx/default.conf       # reverse proxy + static site config
├── monitoring/
│   ├── prometheus/prometheus.yml
│   └── grafana/provisioning/   # auto-provisioned datasource + dashboard
├── scripts/
│   ├── deploy.sh            # build + up + wait-for-healthy
│   ├── healthcheck.sh       # one-shot diagnostic sweep
│   └── backup.sh            # Redis volume backup
├── docker-compose.yml        # core services + monitoring profile
├── docker-compose.prod.yml   # production overrides (registry images, etc.)
├── .github/workflows/        # CI: build & smoke-test on every push
├── docs/ARCHITECTURE.md
├── Makefile
└── .env.example
```

## Container lifecycle commands

These are the core Docker commands this project is built to exercise
directly (all runnable as-is against this stack):

```bash
# Build images from the Dockerfiles
docker compose build

# Start containers in the background
docker compose up -d

# List running containers, including health status
docker compose ps
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

# View logs (all services, or a single one)
docker compose logs -f
docker compose logs -f backend

# Inspect a container in detail (env vars, mounts, health history, network)
docker inspect dp-backend

# Execute a command inside a running container
docker exec -it dp-backend sh
docker exec -it dp-redis redis-cli

# Restart a single service without touching the others
docker compose restart backend

# Stop containers (keeps them, can be started again quickly)
docker compose stop

# Start previously-stopped containers
docker compose start

# Remove containers/networks (add -v to also remove volumes)
docker compose down

# Live resource usage (CPU %, memory, network I/O) per container
docker stats

# Full history of a container's health check results
docker inspect --format='{{json .State.Health}}' dp-backend | python3 -m json.tool
```

A `Makefile` wraps the common ones: `make up`, `make down`, `make logs`,
`make ps`, `make health`, `make restart svc=backend`, `make clean`.

## Health checks & monitoring

Two layers are used here, matching how this is done in real deployments:

1. **Docker-native `HEALTHCHECK`** (in both Dockerfiles): Docker itself
   probes each container periodically and reports `healthy` / `unhealthy`
   / `starting` in `docker ps`. `docker-compose.yml` uses
   `depends_on: condition: service_healthy` so, e.g., the backend won't be
   marked "up" for dependents until Redis is actually ready — not just
   started.
2. **Metrics-based observability**: the backend exposes Prometheus metrics
   at `/metrics` (request latency, default Node.js process metrics).
   cAdvisor exposes per-container CPU/memory/network metrics. node-exporter
   exposes host-level metrics. Grafana visualizes all of it, pre-loaded
   with a "Container Health Overview" dashboard.

Quick checks:

```bash
# Is each container's health check currently passing?
docker inspect --format '{{.Name}}: {{.State.Health.Status}}' dp-frontend dp-backend dp-redis

# Or run the full diagnostic sweep:
./scripts/healthcheck.sh
```

## Troubleshooting

| Symptom | Likely cause | What to check |
|---|---|---|
| `docker compose up` fails to build | Missing files, wrong build context | Re-run with `docker compose build --no-cache` to see the full error |
| Container shows `unhealthy` in `docker ps` | The healthcheck command is failing inside the container | `docker inspect --format='{{json .State.Health}}' <name>` shows the last few probe outputs and exit codes |
| Frontend loads but API calls fail (`/api/status` errors) | Backend isn't healthy yet, or Nginx can't resolve `backend` | `docker compose logs backend`; confirm both are on the `app-net` network with `docker network inspect advanced-docker-project_app-net` |
| Backend keeps restarting | Redis isn't reachable, or the app crashed on boot | `docker compose logs backend` — the structured JSON logs include an `error` field; `docker compose ps` shows `RestartCount` |
| Grafana shows "No data" | Prometheus profile wasn't started, or scrape targets are down | `docker compose --profile monitoring ps`; visit http://localhost:9090/targets to see per-target scrape status |
| Port already in use (`bind: address already in use`) | Something else on your machine is using 8080/9090/3001 | Change the left-hand side of the port mapping in `docker-compose.yml`, e.g. `"8081:80"` |
| Changes to code aren't reflected | Old image is cached | `docker compose up -d --build` (forces a rebuild) |

For anything not listed here, `./scripts/healthcheck.sh` prints container
status, health, live resource stats, and the last 15 log lines from every
service in one shot — start there.

## Deployment best practices used here

- **Multi-stage builds** for the backend, keeping the final image free of
  build-time dependencies.
- **Non-root container users** (`appuser` in the backend image) instead of
  running as root.
- **Minimal base images** (`node:20-alpine`, `nginx:1.27-alpine`) to reduce
  attack surface and image size.
- **`.dockerignore`** in both build contexts so `node_modules`, `.git`, and
  secrets never end up inside an image layer.
- **Explicit `HEALTHCHECK`** in every custom image, plus Compose-level
  `depends_on: condition: service_healthy` so startup order is correct, not
  just "started".
- **Resource limits** (`deploy.resources.limits`) on the backend so a
  runaway process can't starve the host.
- **Graceful shutdown** in the Node.js app (handles `SIGTERM`/`SIGINT`,
  drains in-flight requests, closes the Redis connection) instead of
  relying on Docker's hard kill after the grace period.
- **Named volumes** for anything stateful (Redis, Grafana), so data
  survives `docker compose down` (but not `down -v`).
- **Log rotation** (`json-file` driver with `max-size`/`max-file`) so
  container logs can't fill up the host disk.
- **Compose profiles** to separate the always-on app tier from the
  optional monitoring tier.
- **CI on every push** (`.github/workflows/docker-ci.yml`) that builds both
  images, boots the full stack, and asserts every container reaches
  `healthy` before merging.

## Publishing this to your own GitHub

```bash
cd advanced-docker-project
git init
git add .
git commit -m "Initial commit: advanced Docker deployment project"
git branch -M main
git remote add origin https://github.com/<your-username>/advanced-docker-project.git
git push -u origin main
```

A few notes before you push:

- `.env` is git-ignored on purpose — only `.env.example` gets committed.
  Never commit real secrets.
- The CI workflow (`.github/workflows/docker-ci.yml`) will run
  automatically on push/PR to `main` — no setup needed.
- The publish workflow (`.github/workflows/docker-publish.yml`) only runs
  when you push a version tag (`git tag v1.0.0 && git push --tags`) and
  requires two repo secrets if you want to actually push images to Docker
  Hub: `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`. Skip this if you don't
  need to publish images — everything else in the repo works without it.
- Consider adding a couple of screenshots of the dashboard and the Grafana
  board to a `docs/screenshots/` folder and linking them at the top of this
  README — recruiters and reviewers notice visuals.

## License

MIT — see [`LICENSE`](LICENSE).
