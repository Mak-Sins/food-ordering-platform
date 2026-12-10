# Proposal

## Why

The local Compose stack can run the order-processing services, but it does not yet provide the MongoDB replica set required by Delivery or run Delivery and the Courier Simulator. Prometheus also lacks scrape targets for those services, preventing the local stack from exercising and observing the delivery workflow.

## What Changes

- Add a private, persistent single-node MongoDB replica set to the platform Compose environment, configured for Delivery's transaction requirements.
- Extend Compose to build and run Delivery and the Courier Simulator from their sibling repositories, with dependency health checks and documented service configuration.
- Add Prometheus scrape jobs for Delivery and the simulator, and extend the existing Grafana dashboard with delivery service and workflow metrics.
- Update the platform environment example and README with startup prerequisites, health checks, and verification steps.
- Keep order-event publishers and Courier Simulator implementation in their own repositories; this change integrates them only after their documented contracts and container build inputs are available.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `local-platform-environment`: Add MongoDB replica-set, Delivery, and Courier Simulator services to the local Compose environment and document their operation.
- `observability`: Scrape Delivery and Courier Simulator metrics and include them in the local service dashboard.

## Impact

- Affects `compose.yaml`, `.env.example`, `prometheus/prometheus.yml`, the Grafana dashboard, and the platform README.
- Depends on the sibling Delivery Service Docker image and on the Courier Simulator repository providing its application and Dockerfile.
- End-to-end delivery-event verification additionally depends on transactional outbox publishers being implemented in both Order Services. This change does not modify those repositories or backfill existing orders.
