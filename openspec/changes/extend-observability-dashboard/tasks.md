# Tasks

## 1. Driver and delivery lifecycle panels

- [x] 1.1 Add Drivers panels for total, active, inactive, available, and busy values derived from `delivery_driver_state`; verify the exact `RED/GREEN/YELLOW` mapping and that no duplicate raw gauges are added.
- [x] 1.2 Add Deliveries panels for requests, pending deliveries, failed assignment attempts, completed deliveries, physical duration P50/P95/P99, and waiting-time P50/P95/P99; verify the PromQL uses existing source series and the new lifecycle series with bounded labels.

## 2. Documentation and integration

- [ ] 2.1 Update the README observability section with the new Drivers and Deliveries panels, metric sources, failed-assignment meaning, and Delivery-before-dashboard deployment order; verify documented filenames and metric names match the repository.
- [ ] 2.2 Import the completed dashboard and verify all four rows, existing measurements, and new lifecycle queries with controlled assignment/completion traffic; verify empty histograms remain unavailable rather than becoming zero.

## Workflow follow-up

- Implement and deploy `instrument-delivery-lifecycle-metrics` in `delivery-service` before implementing or verifying task 1.2, and confirm the completion and duration series are scraped.
