# Proposal

## Why

The current Grafana overview presents service, order, delivery, courier, and broker metrics in one flat grid, making it harder to find related signals. Group the existing and planned panels into the four agreed categories so performance and optimization measurements are easy to compare without duplicating metric instrumentation.

## What Changes

- Organize the existing overview dashboard into Drivers, Deliveries, Performance, and Optimization rows, retaining a compact service-availability overview.
- Reuse existing metric families when their semantics match; add panels derived from Delivery performance histograms after the Delivery instrumentation change is implemented and deployed.
- Add PromQL-derived latency percentiles, assignment throughput, database latency, and available JVM/process CPU and memory views. Keep RabbitMQ queue depth in Optimization; defer cache hit ratio until a cache and its metrics exist.
- Preserve the current dashboard import and datasource setup instructions. Do not add raw metric families, exporters, or scrape targets in this platform change.
- **Implementation order:** complete and deploy `instrument-delivery-performance-metrics` in `delivery-service` before implementing dashboard panels that depend on its new time series.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `observability`: Define the four dashboard categories, the performance and optimization views, and the requirement to reuse existing metric families while preserving their meanings.

## Impact

- Grafana dashboard JSON: `grafana/dashboards/food-ordering-overview.json`.
- Dashboard setup documentation in the platform repository.
- Depends on the Delivery service exposing and deploying its new performance histograms before those panels can return data. No Prometheus scrape configuration or service API changes are expected.
