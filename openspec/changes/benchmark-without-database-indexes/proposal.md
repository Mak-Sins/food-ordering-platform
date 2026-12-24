# Proposal

## Why

The current Compose stack uses primary-key, unique, and secondary indexes across the Online Order, In-Store Order, and Delivery databases. A disposable zero-index run is needed to measure their performance impact without changing or risking the normal databases.

## What Changes

- Add an opt-in, isolated PostgreSQL environment for the no-index benchmark; keep the default Compose stack and its persistent data unchanged.
- Make benchmark runs reproducible and distinguishable from indexed runs in saved load-test results and Prometheus/Grafana metrics.
- Document how to run comparable indexed and no-index workloads, verify that benchmark tables have no indexes, and dispose of only the experiment's data.

## Capabilities

### New Capabilities
- `index-free-benchmark-environment`: an isolated, observable Compose benchmark environment for comparing indexed and zero-index application databases.

### Modified Capabilities
None.

## Impact

The Compose overlays and PostgreSQL initialization/migration wiring, load-test runner and summary, Prometheus scrape/query configuration, Grafana dashboard, and platform operating documentation. This environment depends on the opt-in persistence modes in the Online Order, In-Store Order, and Delivery Service experiment branches. The normal database volume, service defaults, and production schemas remain unchanged.
