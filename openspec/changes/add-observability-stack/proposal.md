# Proposal

## Why

The local food-ordering stack exposes readiness checks and logs, but it does not provide a metrics view of order processing, delivery failures, or broker backlog. Running Prometheus through Compose and connecting the existing Grafana service will make these behaviors visible during local development without requiring a separately launched Prometheus executable.

## What Changes

- Add Prometheus to the platform Compose stack, configure scrape targets for the Router, both Order Services, and RabbitMQ, and retain Prometheus time-series data in a named volume.
- Define the service metrics contract for Spring runtime, HTTP, database-pool, routing, persistence, retry, and dead-letter measurements, using bounded-cardinality labels.
- Provide RabbitMQ queue and consumer metrics for input, retry, and dead-letter queues.
- Add a Grafana dashboard file and document connecting the existing host Grafana service to Prometheus and importing the dashboard.
- Keep Grafana host-managed; do not add a Grafana container. Exclude custom Order Generator instrumentation, a PostgreSQL exporter, alerting, and production monitoring configuration from this change.
- Limit implementation in this change to the platform repository. Service-specific instrumentation is follow-on work in the respective repositories, implemented as separate, reviewable changes.

## Capabilities

### New Capabilities

- `observability`: Local Prometheus collection and Grafana visualization of service, order-flow, and RabbitMQ metrics.

### Modified Capabilities

None.

## Impact

This change updates only platform-owned Compose integration, Prometheus scrape configuration, RabbitMQ metrics exposure, dashboard artifact, and run instructions. The Router, Online Order Service, and In-Store Order Service repositories will later need independent changes for their Prometheus registry, endpoint exposure, and application-specific metrics before all targets can report metrics. No order API, message contract, or persistence behavior changes are intended.
