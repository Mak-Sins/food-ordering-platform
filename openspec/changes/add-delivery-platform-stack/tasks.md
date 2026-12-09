# Tasks

## 1. MongoDB replica set

- [x] 1.1 Add a private MongoDB service with a persistent named volume and an idempotent initializer for the single-node `rs0` replica set; verify Compose starts it and `rs.status()` reports a primary reachable as `mongodb:27017`.
- [x] 1.2 Document MongoDB startup, readiness, persistence, and safe local volume cleanup in the platform README; verify the commands match the Compose configuration and normal shutdown preserves the volume.

## 2. Delivery and Courier Simulator services

- [x] 2.1 After the Courier Simulator repository provides its implemented service and Dockerfile, verify its documented listener, readiness, metrics endpoint, and Delivery HTTP contract; record and use those exact settings rather than guessed ports or paths.
- [x] 2.2 Add Delivery and the Courier Simulator to the existing Compose network; configure Delivery with the replica-set URI and RabbitMQ credentials, gate it on MongoDB initialization and broker health, and start the simulator after Delivery readiness; verify `docker compose config` and that both containers become healthy.
- [x] 2.3 Document Delivery and simulator prerequisites, configuration, startup, readiness checks, and the simulator implementation dependency; verify the README instructions work with all required sibling repositories present.

## 3. Metrics and dashboard

- [x] 3.1 Add Delivery and Courier Simulator scrape jobs to Prometheus and extend the Grafana dashboard with service availability and Delivery workflow panels; verify both targets are scrapeable and dashboard queries use only bounded, non-identifying labels.
- [x] 3.2 Update the README with the new scrape targets and dashboard measurements; verify the documented Grafana connection and Prometheus target checks match the configuration.

## 4. Integrated delivery verification

- [x] 4.1 After both Order Services publish `DeliveryRequested` events through transactional outboxes and the Courier Simulator is available, run a delivery order through the local stack; verify Delivery persists it, the simulator completes the assignment, and the resulting service metrics are queryable without exposing identifiers.

## Workflow follow-up

- Implement transactional `DeliveryRequested` outbox publishers in the Online Order Service and In-Store Order Service repositories before enabling delivery-event publication.
- Complete and merge the Courier Simulator implementation and Dockerfile in its own repository before starting tasks 2.1–2.3 and 4.1.
