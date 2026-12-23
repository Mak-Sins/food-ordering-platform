# Design

## Context

Prometheus currently scrapes every five seconds and the dashboard commonly calculates histogram quantiles over five-minute windows. Compose has no container exporter or PostgreSQL query exporter, while the host Grafana instance is configured separately. Existing Router, Order Service, and Delivery application metrics should be reused; generator and Courier metrics are defined by their repo-local changes. See `proposal.md` and both spec deltas.

## Goals / Non-Goals

**Goals:**
- Correlate resource pressure, database and broker behavior, service latency, and simulator progress during a bounded run.
- Keep high-resolution collection isolated from ordinary monitoring.
- Make each latency panel readable and preserve a run's selected multiplier and time range.

**Non-Goals:**
- Change business processing, add tracing across every request, or establish production SLOs.
- Automatically clear databases, queues, or generated orders after a test.
- Add instrumentation already provided by the service repositories.

## Decisions

- Add a Docker Engine API stats exporter to Compose and scrape per-container CPU usage, memory working set, and CPU throttling. Put Docker API access behind a private, read-only allow-list proxy limited to the container list, inspect, stats, and daemon info endpoints required by the exporter. Use stable Compose-service labels and do not publish the proxy or exporter to the host.
- Add `postgres_exporter` with a dedicated least-privilege monitoring role. Enable `pg_stat_statements` at PostgreSQL startup and create the extension for the service databases. Export connection activity, lock waits, and query statistics keyed by database/query ID; do not export secrets, query parameter values, or raw order data.
- Retain the default Prometheus configuration for regular use. Add a Compose overlay and alternate Prometheus configuration for load testing, with a one-second scrape interval and matching timeout. The high-resolution config also scrapes the demo-profile generator. Keep normal five-second collection unchanged.
- Reuse Spring/Micrometer runtime series for heap/non-heap, GC pause, live threads, and Hikari pending connections. Keep the dashboard focused on one metric per panel; show P50/P95/P99 together, and use a selector or operation-specific panels where labels would otherwise create too many lines.
- Organize the existing dashboard into focused categories, adding Latency, Resources, Database, and Load Test views while retaining useful Drivers, Deliveries, Broker, and Optimization views. Use 60-second load-test histogram windows to capture changes without the smoothing of the default five-minute panels.
- Implement a PowerShell runner that performs one selected multiplier per invocation, checks dependencies, sets the generator rate, samples a baseline and the run window through Prometheus, and resets to 1x in a `finally` path. Use a five-minute default duration with an explicit bounded override. Save a local JSON summary with timestamps, multiplier, measured throughput, queue deltas, latency, and resource/database/progress signals; never delete persistent test data.
- When Grafana annotation URL and API credentials are supplied through environment variables, create start/end annotations with the selected multiplier and optional operator note. Without them, still save the run summary and explicitly report that no Grafana annotation was created. Do not store credentials in the repository.
- Report measurements rather than declaring performance pass/fail: no throughput or latency SLO has been selected. The dashboard and summary must make a rising queue or a gap between generated and processed orders visible.

## Risks / Trade-offs

- [Risk] The Docker Engine API can grant host-level control and expose container metadata → Keep the socket only on a dedicated API proxy, disable non-GET methods, allow-list only the required container and info endpoints, keep both proxy and exporter private to the Compose network, and verify that the exporter exposes only the required metrics.
- [Risk] PostgreSQL query statistics add overhead and query metadata can be sensitive → Use a monitoring role, query IDs rather than raw SQL/parameters, and document the statistics reset/retention behavior.
- [Risk] One-second scraping adds storage and CPU overhead → Enable it only through the load-test overlay and retain the default scrape settings otherwise.
- [Risk] P99 values are noisy when a run contains too few observations → Include sample counts and actual throughput in the report; avoid interpreting low-volume percentiles as stable.
- [Risk] A Grafana API may be unavailable or unauthorized → Keep annotation creation conditional and preserve the timestamped local run summary as the fallback record.
- [Risk] Container CPU/memory aggregates can be confused with JVM heap metrics → Label panels explicitly as container versus JVM/process measurements.

## Migration Plan

Add exporters and their configuration without removing existing Prometheus targets or time-series volumes. Enable query statistics during PostgreSQL initialization and grant the monitoring role read-only access. Start the normal stack with the existing configuration; run load tests only with the Compose overlay and demo profile. Rollback by stopping the overlay, removing exporter services/configuration, and reverting the PostgreSQL initialization change; do not delete persistent service databases or Prometheus data.

## Implementation Order

Implement the Delivery driver-pool and Order Generator changes first, then Courier progress metrics, and implement this platform change last so its scrape targets and dashboards can be validated against the completed service endpoints.
