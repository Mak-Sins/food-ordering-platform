# Design

## Context

See `proposal.md` for motivation and scope. The existing Compose stack already runs RabbitMQ, PostgreSQL, the Router, both Order Services, the optional Order Generator, and Prometheus. Delivery has a Java 21 Dockerfile and requires MongoDB transactions, RabbitMQ, and a simulator URL. The Courier Simulator repository currently contains its OpenSpec plan but no application source or Dockerfile; its implementation change has 0/12 tasks complete. The Order Service repositories currently have no `DeliveryRequested` outbox publisher implementation. Grafana is an existing host service, not a Compose container.

## Goals / Non-Goals

**Goals:**

- Add a local MongoDB replica set that is ready for Delivery's transactional operations and retains data across container restarts.
- Run Delivery and the Courier Simulator on the existing private Compose network with correct service-to-service configuration and health ordering.
- Add Prometheus scrape targets and delivery workflow panels while preserving existing order and RabbitMQ observability.
- Keep current local startup, environment, and cleanup instructions accurate.

**Non-Goals:**

- Implement or alter the Courier Simulator, Delivery Service, or Order Service application code.
- Implement transactional outbox publishers or backfill existing orders.
- Run a delivery-event end-to-end test before both publishers and the simulator are implemented.
- Add a Grafana container; continue using the existing host Grafana integration.
- Treat this local Compose configuration as a production deployment.

## Decisions

### Extend the existing Compose project

Keep MongoDB, Delivery, and the Courier Simulator in `compose.yaml` and reuse the existing `platform` network. This preserves one entry point and the current service-DNS approach instead of introducing a second Compose project that would require cross-project networking.

### Initialize MongoDB as a single-node replica set

Run a pinned MongoDB image with replica-set name `rs0`, advertise `mongodb:27017`, and persist its data in a named volume. Use an idempotent initialization service to initiate the replica set and wait for it to become primary. Keep MongoDB un-published to the host; it is a local development dependency accessed by the Delivery container over the Compose network. Do not use this configuration for production or expose it beyond the local Docker network.

Make Delivery depend on both a healthy MongoDB process and successful replica-set initialization, as well as a healthy RabbitMQ broker. This avoids starting transactional persistence against a standalone or uninitialized MongoDB instance.

### Start Delivery before the simulator

Configure Delivery with `MONGODB_URI=mongodb://mongodb:27017/delivery?replicaSet=rs0`, the existing RabbitMQ service address and credentials, and the simulator's Compose service URL. The platform's `RABBITMQ_USER` and `RABBITMQ_PASSWORD` values map to Delivery's documented `RABBITMQ_USERNAME` and `RABBITMQ_PASSWORD` settings.

The simulator must start only after Delivery is healthy because it reconciles its initial state from Delivery. It receives the documented Delivery HTTP URL and no MongoDB connection configuration. Delivery does not require the simulator to be healthy at startup; its persisted dispatch worker retries simulator work independently.

The Courier Simulator repository currently has no runnable service, Dockerfile, port, or metrics path. Do not invent these values in Compose. Complete that repository's implementation and packaging task first, then use its documented listener, readiness, and metrics configuration and verify the HTTP contract against Delivery.

### Preserve the existing order flow and defer delivery-event E2E

Do not change existing order service wiring, RabbitMQ topology, order databases, or the opt-in `demo` profile. The platform provides the canonical event contract, but neither Order Service currently has a `DeliveryRequested` outbox publisher. Verify Compose startup and service readiness independently; reserve the complete simulated-order flow check for after both publishers and the Simulator implementation are available.

### Extend current Prometheus and dashboard configuration

Add a Delivery scrape job for `/actuator/prometheus`. Add the Courier Simulator job using the path and port established by its implementation rather than assuming a default. Extend the existing Grafana dashboard with service availability and Delivery intake, state, assignment-work, and dispatch measurements using bounded metric labels. Preserve current Router, Order Service, and RabbitMQ targets and panels. Keep Grafana host-based as currently documented.

### Document startup and data handling

Update `.env.example` only for values actually required by the chosen local services. Document Compose startup, the Mongo replica-set health state, Delivery and simulator readiness, Prometheus targets, and the existing host Grafana workflow. Normal `docker compose down` preserves the MongoDB volume; volume deletion remains an explicit destructive reset for disposable local data.

## Risks / Trade-offs

- **Simulator source and container are not available yet** → Make simulator integration and scrape configuration contingent on completion of its implementation and Dockerfile; use only its final documented port and metrics path.
- **Order Services cannot yet publish delivery events** → Do not claim end-to-end delivery verification; track publisher implementation as a separate cross-repository prerequisite.
- **Replica-set initialization or advertised hostname is wrong** → Make initialization idempotent, advertise the Compose DNS name, gate Delivery on primary readiness, and verify a transaction-capable connection before declaring the stack ready.
- **Unauthenticated local MongoDB is reachable from peer containers** → Do not publish its port to the host, document that this is local-only, and require production deployments to provide separately secured MongoDB configuration.
- **Old MongoDB volume contains stale replica-set metadata** → Preserve data by default and document explicit reset steps only for disposable local state.

## Migration Plan

1. Complete and package the Courier Simulator in its own repository; confirm its HTTP contract, listen port, readiness endpoint, and metrics endpoint.
2. Add MongoDB and its idempotent replica-set initialization, then build Delivery against MongoDB and RabbitMQ health conditions.
3. Add the simulator service after Delivery readiness and wire both services using their documented internal addresses.
4. Add the Prometheus jobs and dashboard panels, then validate Compose configuration and service readiness.
5. After transactional outbox publishers exist in both Order Services, enable a delivery order and verify persistence, dispatch, simulator completion, and metrics end to end.
6. Roll back by stopping the added services while retaining the MongoDB volume. Remove the volume only when its data is confirmed disposable.

## Open Questions

None. The simulator's exact listener and metrics settings are intentionally delegated to its implementation contract before its Compose integration task begins.
