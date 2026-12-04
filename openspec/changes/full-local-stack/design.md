# Design

## Context

See `proposal.md` for motivation. The platform Compose file currently defines RabbitMQ and PostgreSQL only. The four runtime repositories are sibling directories: `router-service`, `online-order-service`, `in-store-order-service`, and `order-generator`. The Order Services expose readiness endpoints that check PostgreSQL; Router readiness checks RabbitMQ.

## Goals / Non-Goals

**Goals:**

- Build the application images from the existing sibling checkouts without copying service source into the platform repository.
- Keep RabbitMQ and PostgreSQL as the shared local dependencies while preserving the Order Services' isolated databases and credentials.
- Allow developers to start the order-processing services without producing orders, and opt into continuous order generation for a demo.
- Provide repeatable checks for service readiness and correct persistence by order type.

**Non-Goals:**

- Change service APIs, message schema, retry policy, or persistence behavior.
- Add Prometheus/Grafana, production deployment configuration, or new application runtime dependencies.
- Add Docker-level health probes to the application images; use their existing readiness endpoints for verification.

## Decisions

### Extend the existing Compose file

Keep infrastructure and applications in the platform repository's single `compose.yaml`. Use relative build contexts for the four sibling repositories and the existing Compose network for service-to-service traffic. This avoids a second Compose file that could drift from infrastructure configuration.

Map the Router to host port `8080`, Online Order Service to `8081`, and In-Store Order Service to `8082`; keep the existing RabbitMQ and PostgreSQL host ports. Containers use Compose service DNS names and their internal ports instead of host-published ports.

### Keep order generation behind a profile

Make the Router and both Order Services part of the default stack. Put the Order Generator under the `demo` profile, so `docker compose up --build` does not generate orders unexpectedly. Developers who want to see the full flow can start the profile explicitly. This is preferred over always-on generation because the generator continuously creates new orders.

### Reuse local environment values and dependency ordering

Reuse the platform `.env` values for RabbitMQ credentials and each Order Service's database name, username, and password. Configure application containers with `rabbitmq:5672`, `postgres:5432`, and service DNS names for the internal HTTP destinations.

Use the existing RabbitMQ and PostgreSQL health checks to gate dependent application startup. Start the Router after the broker and Order Service containers; start the demo generator after the Router container. The applications retain their own connection/retry behavior, so Compose startup ordering is not treated as proof of application readiness.

### Verify application readiness and end-to-end persistence

Document checks against the existing `/actuator/health/readiness` endpoints, application logs, RabbitMQ management UI, and both PostgreSQL databases. Smoke verification publishes valid orders of each type through the Router and confirms that each appears only in its owning database. Avoid adding a separate integration harness or changing the canonical order contract in this change.

### Preserve local data by default

Keep the named RabbitMQ and PostgreSQL volumes. Normal stop/down instructions preserve local state; document volume removal only as an explicit destructive reset for disposable data.

## Risks / Trade-offs

- **Sibling build contexts are unavailable in a partial checkout** -> Document that all five repositories must be siblings before building the full stack.
- **The demo continuously creates data** -> Keep the generator opt-in and explain how to stop the demo.
- **Container startup does not guarantee application readiness** -> Verify the existing readiness endpoints and inspect logs rather than relying only on Compose dependency order.
- **Persistent volumes can retain stale test data** -> Preserve data during normal cleanup and clearly separate destructive reset instructions.

## Migration Plan

No schema or service migration is required. Ensure all sibling repositories are checked out beside the platform repository and `.env` contains local credentials. Start the core stack with `docker compose up --build`; start the complete demo with `docker compose --profile demo up --build`. Verify readiness, generated submissions, and database ownership. Stop the applications and infrastructure with Compose while retaining named volumes; use an explicit volume reset only when the local data is disposable.
