# Tasks

## 1. Isolated benchmark environment

- [ ] 1.1 Add the opt-in Compose overlay with a separate no-index PostgreSQL service and named volume; verify `docker compose -f compose.yaml -f compose.no-index.yaml config` resolves the benchmark database independently from `postgres_data`.
- [ ] 1.2 Wire the benchmark services and PostgreSQL exporter to the isolated database and explicit no-index service profiles; verify the rendered Compose configuration targets the no-index database while the default configuration still targets the indexed database.
- [ ] 1.3 Document no-index startup, zero-index verification, and narrowly scoped disposal, and explain that the indexed baseline is a separate operator-run on `master`; verify each documented Compose command resolves successfully and disposal names only the no-index volume.

## 2. Variant-aware measurements

- [ ] 2.1 Add `database_variant=no-index` to the experiment scrape configuration and make Grafana benchmark queries select that variant; verify the queries return only no-index series without changing the default/master configuration.
- [ ] 2.2 Extend the load-test runner to record the no-index variant with the configured workload and measurements while preserving missing-metric reporting; add Pester coverage and verify it with `Invoke-Pester -Script .\scripts\run-load-test.Tests.ps1`.

## 3. End-to-end benchmark validation

- [ ] 3.1 Start only the no-index experiment profile and smoke-test service readiness, a routed order's expected persistence/delivery, metrics availability, and zero application-table indexes in all three benchmark databases; verify normal database storage remains unchanged and do not switch to or modify `master`.
