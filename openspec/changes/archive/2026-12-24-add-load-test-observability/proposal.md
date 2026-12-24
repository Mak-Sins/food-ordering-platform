# Proposal

## Why

The current five-second scrape interval, five-minute latency windows, and limited process-level resource panels make short spikes and container bottlenecks difficult to localize. The platform needs per-container, JVM, PostgreSQL, broker, generator, and Courier signals together with a repeatable load-test workflow that correlates those measurements.

## What Changes

- Add container-level CPU, memory, and throttling collection and PostgreSQL query, connection, and lock-wait statistics.
- Scrape existing JVM/connection-pool metrics and the new generator and Courier progress metrics without duplicating service instrumentation.
- Organize the Grafana dashboard into focused categories, including a Latency section with one panel per metric and P50/P95/P99 lines; keep label groupings from overwhelming panels.
- Provide a focused, repeatable load-test runner that uses a selected supported multiplier and duration, records actual generated/processed throughput, queue growth, stage latency, and resource measurements, and marks the run for later correlation.
- Keep high-resolution scraping and shorter percentile windows scoped to load testing so ordinary local monitoring retains its current lower-overhead settings.

## Capabilities

### New Capabilities
- `load-testing`: Defines a repeatable, bounded benchmark run and the measurements and run markers needed to compare its results.

### Modified Capabilities
- `observability`: Expands local collection and visualization to cover per-container resources, JVM pressure, PostgreSQL query activity, load-generator throughput, Courier progress, and readable latency panels.

## Impact

Affected platform Compose and Prometheus configuration, Grafana dashboard and alerting/annotation setup, load-test scripts and documentation, and PostgreSQL initialization/exporter configuration. This plan depends on repo-local changes in `order-generator` and `courier-simulation` to expose their metrics; it does not add instrumentation to the existing Router or Order Services where the required latency/runtime metrics are already available.
