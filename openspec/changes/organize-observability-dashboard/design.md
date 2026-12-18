# Design

## Context

See `proposal.md` for motivation and `specs/observability/spec.md` for the behavior contract. The current dashboard is one imported JSON dashboard with a Prometheus datasource variable and a flat grid of panels. Prometheus already scrapes the Router, both Order Services, Delivery, Courier Simulator, and RabbitMQ. The README documents datasource setup and dashboard import. Delivery performance timers are defined by the separate `instrument-delivery-performance-metrics` change.

## Goals / Non-Goals

**Goals:**
- Keep one dashboard and make its existing measurements easier to scan by category.
- Derive percentiles and throughput from the histogram series rather than adding metric families.
- Clearly distinguish similarly named measurements and avoid presenting unavailable measurements as real data.

**Non-Goals:**
- Add Prometheus targets, exporters, service instrumentation, or new raw metric families.
- Add cache panels before a cache and its hit/miss measurements exist.
- Add a separate dashboard or change service behavior.

## Decisions

- **Keep the existing dashboard identity and datasource variable.** Add collapsible Grafana rows for Drivers, Deliveries, Performance, and Optimization while retaining the service-availability panel as a compact overview above them. This preserves existing import and datasource setup; a second dashboard was considered but would make the categories less directly accessible.
- **Place panels by the behavior measured.** Drivers uses Delivery's existing driver-state gauge without inferring active/available totals. Deliveries groups delivery and assignment states, event-intake and simulator-dispatch outcomes, and relevant Courier activity. Performance groups current order and simulator latency/outcome panels with the Delivery driver-selection, assignment, and database-operation histograms. Optimization groups successful-assignment throughput, available process/JVM CPU and memory series, and RabbitMQ queue depth, unacknowledged messages, and consumers.
- **Compute views from existing series.** Use `histogram_quantile` over rates of the histogram bucket series for P50, P95, and P99, retaining bounded outcome or operation dimensions where useful. Use `rate(delivery_assignment_duration_seconds_count{outcome="assigned"}[5m])` for successful assignments per second. Inspect existing scraped process/JVM series before adding resource queries; do not introduce a container exporter. No cache-hit-ratio panel is added until a cache metric source exists.
- **Preserve metric semantics.** Keep `food_order_delivery_duration_seconds` labeled as Router-to-order-service delivery latency, not physical courier delivery duration. Display Delivery driver-state labels as emitted rather than deriving driver totals that the source does not expose.
- **Keep dashboard setup documentation in place.** Update the README's existing Prometheus and Grafana section to describe the category rows, which new Delivery series supply the latency panels, and the prerequisite deployment order.

## Risks / Trade-offs

- **New Delivery panels have no data before the Delivery change is deployed** → Complete and deploy `instrument-delivery-performance-metrics` before applying this dashboard change; validate the series at the Delivery Prometheus endpoint and Prometheus targets.
- **Low traffic can make histogram quantiles sparse or absent** → Treat an empty result as no observations, not zero latency, and validate queries with a controlled assignment workload.
- **Existing measurements can be mistaken for unavailable business totals** → Preserve source labels and use panel titles that state exactly what each series measures.
- **Process/JVM metric names differ by runtime** → Query only series confirmed at the currently scraped endpoints and document omitted series rather than adding new exporters.

## Migration Plan

1. Implement and deploy the Delivery instrumentation change.
2. Confirm the new histogram buckets, counts, and sums are exposed and scraped.
3. Update the existing dashboard JSON and README, then import the dashboard JSON into Grafana using the existing Prometheus datasource.
4. Verify each category row and query with populated data.

Rollback by restoring the prior dashboard JSON and re-importing it. This change adds no persisted data or scrape-target configuration, so rollback requires no service or data migration.
