# Design

## Context

See `proposal.md` for motivation and `specs/observability/spec.md` for behavior. The platform Compose network already contains RabbitMQ, the Router, and both Order Services. The Spring applications currently expose only Actuator health; their source and build files are in sibling repositories. Grafana is installed as a Windows service, while Prometheus is currently launched manually.

## Goals / Non-Goals

**Goals:**

- Run the Prometheus collector and its configuration from the platform Compose project.
- Scrape application metrics over Compose DNS and RabbitMQ metrics over the private network.
- Provide a dashboard artifact that can be imported into the existing host Grafana.
- Keep local-only monitoring access and avoid order-identifier metric labels.
- Keep each service's instrumentation work isolated to its own repository and reviewable commit.

**Non-Goals:**

- Add a Grafana container or manage the existing Windows Grafana service.
- Instrument the standalone Order Generator or add a PostgreSQL exporter.
- Add alerting, tracing, production deployment, or changes to order processing behavior.
- Edit sibling service repositories as part of this platform-repository change; their instrumentation requires separate repo-local changes.

## Decisions

### Run Prometheus as a default Compose service

Use the official Prometheus container with a pinned image version. Mount a platform-owned scrape configuration read-only, attach Prometheus to the existing `platform` network, publish its UI only on `127.0.0.1:9090`, and store its time-series database in a named volume. This removes the need to launch `prometheus.exe` and keeps monitoring data across container restarts. A Compose profile was considered, but the stated goal is for Prometheus to run with the normal project stack.

### Scrape containers by service DNS

Configure Prometheus to scrape the Router and both Order Services at their Compose service names on port 8080 using `/actuator/prometheus`. The applications must add the Prometheus registry and expose only `health` and `prometheus` management endpoints in their respective repositories. Scraping the host-published ports was rejected because service DNS avoids host routing and port-mapping dependencies.

### Collect RabbitMQ metrics internally

Enable RabbitMQ's Prometheus metrics plugin and scrape its metrics endpoint from the `platform` network. Do not publish the metrics port to the host; the existing RabbitMQ management UI remains separate. This exposes queue-ready, unacknowledged, and consumer measurements without adding a separate exporter container.

### Define order metrics at their decision points

Future repo-local changes will instrument the Router's delivery outcomes, retry and dead-letter results, and downstream delivery duration, plus each Order Service's created and equivalent-replay outcomes and persistence duration. Use existing decision points so counters reflect actual outcomes rather than incoming requests. Standardize the exported metrics as `food_order_delivery_total`, `food_order_delivery_duration_seconds`, `food_order_persistence_total`, and `food_order_persistence_duration_seconds`. Use only bounded order-type, outcome, and failure-category labels; never tag order IDs, product IDs, payload fields, or raw exception messages.

### Keep Grafana host-managed

Configure the existing Grafana service to use `http://127.0.0.1:9090` as its Prometheus data source. The explicit IPv4 address matches Compose's loopback binding and avoids host IPv6 resolution delays. Store one dashboard JSON file in the platform repository and document importing it through Grafana's UI. Containerizing Grafana or adding host-specific automatic provisioning was rejected to avoid conflicting with the user's existing Windows service.

### Keep this change platform-scoped

This change modifies only files in the platform repository. It configures scrape jobs for the expected service endpoints and the dashboard queries for the agreed metric names, but it does not change application source in sibling repositories. The service endpoints and custom metrics are prerequisites delivered by later repo-local changes.

### Sequence service work independently

The platform repository owns Compose, Prometheus configuration, RabbitMQ metrics exposure, dashboard JSON, and run documentation. Router and Order Service instrumentation must be delivered through separate repository-local changes, one service at a time, before their scrape targets can report metrics. The platform integration must be verified after those endpoints are available.

## Risks / Trade-offs

- **Application scrape targets remain down until sibling service changes are delivered** -> Treat the per-service instrumentation changes as explicit prerequisites to final all-target verification.
- **Metric labels can create excessive time-series cardinality** -> Restrict labels to bounded order types, outcomes, and failure categories; test that identifiers never appear as labels.
- **Actuator metrics could expose internal details if more endpoints are enabled** -> Expose only health and Prometheus metrics and keep application host ports bound to loopback.
- **Host Grafana and Compose Prometheus use different network contexts** -> Publish Prometheus only on host loopback and document the host data-source URL separately from Compose scrape addresses.
- **Prometheus data consumes disk over time** -> Use a named volume and a documented finite retention period suitable for local development.

## Migration Plan

1. In the platform repository, enable RabbitMQ metrics and add Prometheus configuration, Compose service, and persistent storage.
2. Add the Grafana dashboard JSON and instructions for configuring the host data source and importing the dashboard.
3. Verify the Compose configuration, Prometheus UI, RabbitMQ scrape, and configured Spring scrape targets. Targets become healthy as their separate service-repo instrumentation changes are delivered.
4. In later, separate repo-local changes, add and verify the metrics registry, endpoint, and bounded business metrics in the Router, Online Order Service, and In-Store Order Service, one repository at a time; then verify all targets and dashboard panels together.
5. To roll back platform monitoring, stop/remove the Prometheus service while preserving its volume unless the user deliberately wants to erase local metric history. Revert service-specific metrics only through their respective repository changes.
