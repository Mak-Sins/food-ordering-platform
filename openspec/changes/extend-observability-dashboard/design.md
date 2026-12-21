# Design

## Context

See `proposal.md` for motivation and `specs/observability/spec.md` for the behavior contract. The existing dashboard already has four category rows and Prometheus datasource setup. Delivery lifecycle metrics are defined by the sibling `instrument-delivery-lifecycle-metrics` change.

## Goals / Non-Goals

**Goals:**
- Add driver totals and delivery lifecycle views to the existing dashboard.
- Derive views from existing source series when their semantics match.
- Preserve metric meaning and avoid duplicate raw instrumentation.

**Non-Goals:**
- Add service instrumentation or scrape targets.
- Add container exporters or cache metrics.
- Represent physical courier failure because no source series exists.

## Decisions

- **Derive driver totals from `delivery_driver_state`.** Use `sum(delivery_driver_state)` for total, `sum(delivery_driver_state{state=~"GREEN|YELLOW"})` for active, `delivery_driver_state{state="RED"}` for inactive, `delivery_driver_state{state="GREEN"}` for available, and `delivery_driver_state{state="YELLOW"}` for busy.
- **Reuse existing delivery sources.** Requests use `sum(delivery_event_intake_total)` across outcomes. Pending uses `delivery_delivery_state{state="PENDING"}`. Failed delivery attempts use `sum(delivery_assignment_duration_seconds_count{outcome="error"})` and are labeled as failed assignment attempts.
- **Use lifecycle histogram series for duration views.** Display P50/P95/P99 with `histogram_quantile` over rates of `delivery_duration_seconds_bucket` and `delivery_waiting_time_seconds_bucket`.
- **Use the completion counter directly.** Display `deliveries_completed_total` without a derived current-state approximation.
- **Keep empty results empty.** Do not add `or vector(0)` or Grafana no-value zero fallbacks to histograms or counters; missing observations remain unavailable.
- **Keep the existing dashboard identity and datasource variable.** Update only the existing dashboard JSON and README.

## Risks / Trade-offs

- **Driver state mapping may be misunderstood** → Panel titles and legends state the exact state mapping and do not infer additional states.
- **Failed assignment is not physical courier failure** → Label the panel explicitly as failed assignment attempts.
- **Sparse histogram traffic yields no quantiles** → Keep empty results unavailable and validate with controlled assignment workload.
- **Metric names can drift across repos** → Verify the deployed Delivery endpoint and Prometheus series before dashboard import.

## Migration Plan

1. Implement and deploy `instrument-delivery-lifecycle-metrics`.
2. Verify `deliveries_completed_total`, `delivery_duration_seconds`, and `delivery_waiting_time_seconds` are scraped.
3. Update the existing dashboard JSON and README.
4. Import the dashboard and verify all four rows and all new queries with controlled traffic.

Rollback by restoring the prior dashboard JSON and re-importing it. No service or data migration is required.
