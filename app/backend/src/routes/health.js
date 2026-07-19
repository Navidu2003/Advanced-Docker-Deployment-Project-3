const express = require("express");
const router = express.Router();

// This endpoint is used by:
//  1) Docker's HEALTHCHECK instruction (see backend/Dockerfile)
//  2) docker-compose healthcheck / depends_on condition
//  3) Prometheus blackbox-style liveness checks
//
// It intentionally checks real dependencies (Redis) instead of just
// returning 200 unconditionally, so a broken dependency is surfaced
// as an unhealthy container in `docker ps`.
module.exports = (redisClient) => {
  router.get("/health", async (req, res) => {
    const checks = {
      server: "ok",
      redis: "unknown",
    };

    try {
      const pong = await redisClient.ping();
      checks.redis = pong === "PONG" ? "ok" : "degraded";
    } catch (err) {
      checks.redis = "unreachable";
    }

    const healthy = Object.values(checks).every((v) => v === "ok");

    res.status(healthy ? 200 : 503).json({
      status: healthy ? "healthy" : "unhealthy",
      checks,
      uptimeSeconds: Math.floor(process.uptime()),
      timestamp: new Date().toISOString(),
    });
  });

  // Kubernetes-style split (kept here even though this project targets
  // plain Docker, so upgrading to k8s/Swarm later is a drop-in change).
  router.get("/live", (req, res) => res.status(200).json({ status: "alive" }));

  return router;
};
