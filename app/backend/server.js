const express = require("express");
const cors = require("cors");
const morgan = require("morgan");
const Redis = require("ioredis");
const client = require("prom-client");

const logger = require("./src/utils/logger");

const app = express();
const PORT = process.env.PORT || 3000;
const REDIS_HOST = process.env.REDIS_HOST || "redis";
const REDIS_PORT = process.env.REDIS_PORT || 6379;

// ---- Redis connection (with sane retry/backoff for container restarts) ----
const redisClient = new Redis({
  host: REDIS_HOST,
  port: REDIS_PORT,
  retryStrategy: (times) => Math.min(times * 200, 2000),
  maxRetriesPerRequest: 3,
});

redisClient.on("connect", () => logger.info("Connected to Redis", { host: REDIS_HOST }));
redisClient.on("error", (err) => logger.error("Redis connection error", { error: err.message }));

// ---- Prometheus metrics ----
client.collectDefaultMetrics({ prefix: "backend_" });

const httpRequestDuration = new client.Histogram({
  name: "http_request_duration_seconds",
  help: "Duration of HTTP requests in seconds",
  labelNames: ["method", "route", "status_code"],
  buckets: [0.01, 0.05, 0.1, 0.3, 0.5, 1, 2, 5],
});

app.use((req, res, next) => {
  const end = httpRequestDuration.startTimer();
  res.on("finish", () => {
    end({ method: req.method, route: req.path, status_code: res.statusCode });
  });
  next();
});

app.use(cors());
app.use(express.json());
app.use(morgan("combined"));

// ---- Routes ----
app.use("/api", require("./src/routes/api")(redisClient, logger));
app.use("/api", require("./src/routes/health")(redisClient));

app.get("/metrics", async (req, res) => {
  res.set("Content-Type", client.register.contentType);
  res.end(await client.register.metrics());
});

app.get("/", (req, res) => {
  res.json({ message: "Backend API is running. See /api/status and /api/health." });
});

// ---- Graceful shutdown ----
// Critical for correct container lifecycle behavior: when Docker sends
// SIGTERM (on `docker stop`), we want to finish in-flight requests and
// close the Redis connection instead of being hard-killed after the
// default 10s grace period.
const server = app.listen(PORT, () => {
  logger.info(`Backend listening on port ${PORT}`);
});

function shutdown(signal) {
  logger.info(`Received ${signal}, shutting down gracefully`);
  server.close(() => {
    redisClient.quit();
    logger.info("Shutdown complete");
    process.exit(0);
  });
  // Force-exit if shutdown hangs
  setTimeout(() => process.exit(1), 8000).unref();
}

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));
