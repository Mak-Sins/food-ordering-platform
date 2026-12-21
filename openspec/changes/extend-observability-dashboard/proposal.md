# Proposal

## Why

The current dashboard has the performance and optimization rows, but it does not display the remaining driver and delivery lifecycle metrics from the mentor scope.

## What Changes

- Add Drivers panels derived from existing `delivery_driver_state` labels:
  - total: sum of all driver states;
  - active: `GREEN` plus `YELLOW`;
  - inactive: `RED`;
  - available: `GREEN`;
  - busy: `YELLOW`.
- Add Deliveries panels that reuse existing series where semantics match:
  - requests: sum of `delivery_event_intake_total`;
  - pending: `delivery_delivery_state{state="PENDING"}`;
  - failed assignment attempts: `delivery_assignment_duration_seconds_count{outcome="error"}`.
- Add completed-delivery and duration panels from the Delivery lifecycle metrics:
  - `deliveries_completed_total`;
  - P50/P95/P99 of `delivery_duration_seconds`;
  - P50/P95/P99 of `delivery_waiting_time_seconds`.
- Preserve the existing dashboard UID, datasource variable, and category rows.
- Do not add raw duplicate metrics or container exporters.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `observability`: Extend the Grafana dashboard contract with driver and delivery lifecycle views, including reuse and bounded-label rules.

## Impact

- Grafana dashboard JSON under `grafana/dashboards/`.
- Platform README observability section.
- Depends on the Delivery lifecycle metrics change being implemented and deployed before the new completion/duration panels are used.
