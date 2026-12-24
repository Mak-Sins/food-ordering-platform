# Design

## Context

See `proposal.md` for motivation and `specs/index-free-benchmark-environment/spec.md` for the behavior contract. The current Compose stack uses one PostgreSQL service and persistent volume for all three application databases. The load-test overlay enables high-resolution Prometheus collection, while the existing runner saves timestamped summaries without a database-variant field.

## Goals / Non-Goals

**Goals:**
- Run an opt-in zero-index profile against storage separate from normal Compose data.
- Produce repeatable, clearly identified no-index measurements for later comparison with the indexed master baseline.
- Make zero-index verification and disposal explicit and safe.

**Non-Goals:**
- Run the indexed baseline as part of this change or switch to, modify, or benchmark `master`.
- Remove data from, or alter the schema of, the normal database.
- Change order contracts or normal application behavior.

## Decisions

- **Use a separate PostgreSQL service and named volume for the no-index profile.** The Compose overlay directs the benchmark services and PostgreSQL exporter to that service. The default `postgres_data` volume remains the indexed baseline and is never reused for the experiment. This is safer than dropping indexes from an existing database and makes reset/disposal scoped.
- **Run only the no-index variant in this experiment.** Record `databaseVariant=no-index` in the load-test summary and use the same workload settings intended for the later master run. The operator captures the indexed baseline separately on `master` and compares Grafana snapshots; implementation and verification do not switch to or modify `master`.
- **Label no-index scrape targets.** The experiment's Prometheus configuration applies `database_variant=no-index` to service and database measurements, and Grafana filters the benchmark measurements by that label. The default/master configuration is not changed.
- **Verify the schema before collecting results.** The runner or documented verification command checks application data tables in each service database and fails the no-index run if any application-table index exists. PostgreSQL system catalogs and migration metadata are not benchmark application tables.
- **Keep profile-specific schema selection in each service repository.** The platform overlay only selects the no-index profile and isolated connection settings; the service branches own their no-index migrations and persistence behavior.
- **Make disposal a separate, narrowly scoped operation.** Documentation names the no-index Compose project/volume and does not use a broad volume-removal command. Prometheus data and the normal database volume are preserved.

## Risks / Trade-offs

- [Running both variants at once can distort latency and resource comparisons] → Document and automate sequential runs with matching workload settings.
- [A mistaken Compose command could use or delete normal data] → Use a distinct database service/volume, keep the default profile unchanged, and test the documented disposal command against the explicit no-index resource name.
- [Changing scrape labels/config can make historical queries appear empty] → Keep the Prometheus data volume, include the no-index variant in the summary, and test Grafana and runner queries against the no-index targets.
- [The no-index profile can accidentally leave an index behind] → Require an index-catalog check across all three benchmark databases before treating a run as valid.

## Migration Plan

1. Add the opt-in Compose overlay, no-index database volume, exporter wiring, and variant-specific Prometheus configuration.
2. Add runner and dashboard support for selecting and recording the database variant.
3. Build the stack using the service experiment branches and initialize the isolated database from each service's no-index migrations.
4. Verify zero indexes and run a no-index end-to-end smoke test, including service readiness, order flow, and metrics. Do not run the indexed baseline; the operator captures it separately on `master`.
5. Dispose of only the no-index database volume when the experiment is no longer needed. Rollback consists of omitting the overlay and continuing to use the unchanged default Compose stack.
