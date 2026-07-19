# Architecture

```mermaid
flowchart LR
    User(["Browser"]) -->|":8080"| FE["Nginx (frontend)\ncontainer: dp-frontend"]
    FE -->|"/api/* proxy_pass"| BE["Node.js API (backend)\ncontainer: dp-backend"]
    BE --> RD[("Redis\ncontainer: dp-redis")]

    BE -.->|"/metrics"| PROM["Prometheus\ncontainer: dp-prometheus"]
    CAD["cAdvisor\ncontainer: dp-cadvisor"] -.->|"container metrics"| PROM
    NE["node-exporter\ncontainer: dp-node-exporter"] -.->|"host metrics"| PROM
    PROM --> GRAF["Grafana\ncontainer: dp-grafana\n:3001"]

    subgraph app-net [Docker bridge network: app-net]
        FE
        BE
        RD
        PROM
        CAD
        NE
        GRAF
    end
```

## Request flow

1. The browser talks only to Nginx on port `8080`.
2. Nginx serves static files directly and reverse-proxies any `/api/*`
   request to the `backend` service over the internal `app-net` Docker
   network (containers reach each other by service name, not `localhost`).
3. The backend reads/writes a visit counter in Redis and reports its own
   health (including Redis reachability) at `/api/health`.
4. Prometheus scrapes: the backend's own `/metrics`, cAdvisor (per-container
   resource usage), and node-exporter (host-level resource usage).
5. Grafana visualizes everything Prometheus collects, pre-provisioned with a
   "Container Health Overview" dashboard on first boot.

## Why this shape

- **Separation of concerns**: static assets, application logic, and data
  storage are three separate containers, each with a single responsibility —
  this mirrors how real production systems are decomposed.
- **Internal-only communication**: only the frontend publishes a host port
  by default; the backend and Redis are reachable only from inside the
  Docker network, reducing attack surface.
- **Observability is not bolted on**: the monitoring tier is a separate
  Compose *profile* so it can be toggled independently, but it exists from
  day one rather than as an afterthought.
- **Stateless app containers, stateful data container**: `frontend` and
  `backend` can be killed/restarted/scaled freely; only `redis` owns a
  named volume, which is what actually needs backing up.
