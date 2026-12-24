# Tasks

## 1. Add resource and database collection

- [x] 1.1 Add a Docker Engine API stats exporter behind a read-only allow-list proxy and a least-privilege PostgreSQL exporter to Compose, enable `pg_stat_statements` for the service databases, and configure default Prometheus scrapes; verify `docker compose config`, live exporter targets, and distinct per-container resource series.
- [x] 1.2 Document exporter startup, monitoring credentials, query-statistics privacy, and normal-stack behavior; verify the documented Compose commands work without publishing exporter ports to the host.

## 2. Add high-resolution load-test collection

- [x] 2.1 Add a Prometheus load-test configuration and Compose overlay with one-second scraping, the demo-profile generator target, and short histogram windows; verify the overlay renders with `docker compose ... config` and Prometheus accepts the configuration.
- [x] 2.2 Document how to start and stop the load-test profile while preserving the normal five-second collection settings; verify both normal and load-test configurations retain the existing service targets.

## 3. Organize the observability dashboard

- [x] 3.1 Add focused Latency, Resources, Database, and Load Test categories while retaining useful existing categories; ensure each latency panel shows P50/P95/P99 and uses selectors or focused panels where labels would otherwise create excessive lines.
- [x] 3.2 Add per-container CPU/memory/throttling, JVM/connection-pool, PostgreSQL, generator, and Courier progress views; validate dashboard JSON and verify its PromQL expressions against the local Prometheus targets.

## 4. Create the focused load-test runner

- [x] 4.1 Implement a PowerShell runner for one supported multiplier and bounded duration, with dependency checks and a guaranteed reset to 1x; test invalid inputs and verify interruption does not leave the generator at an unintended rate.
- [x] 4.2 Collect actual generated/processed throughput, queue deltas, stage latency, resources, database pressure, and Courier progress into a timestamped local summary; test that missing metrics are reported rather than presented as successful results.
- [x] 4.3 Add optional Grafana start/end annotations using environment-provided credentials and document the no-credentials fallback; verify no credentials are written to repository files.

## 5. Validate an integrated run

- [x] 5.1 After the Order Generator and Courier metric changes are available, run a bounded 30x or 40x demo test and verify the summary and dashboard correlate the selected multiplier with throughput, latency, queue, resource, database, and progress measurements.
