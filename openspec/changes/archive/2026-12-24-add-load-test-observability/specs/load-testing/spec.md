# Spec Delta

## Purpose

Defines repeatable, bounded load-test runs that correlate requested generator rates with actual order processing, queue growth, service latency, and resource pressure.

## ADDED Requirements

### Requirement: Run a bounded test at one selected generation rate
The platform SHALL provide a load-test runner that accepts one supported multiplier and a bounded duration, verifies required services and metrics are available, and runs that multiplier without silently changing it mid-run.

#### Scenario: Start a valid focused test
- **WHEN** a developer selects one supported multiplier and a valid duration and the required services are ready
- **THEN** the runner starts one test at that multiplier and records its start and end times

#### Scenario: Required test dependency is unavailable
- **WHEN** the generator, Prometheus, or a required service is unavailable before the run
- **THEN** the runner reports the unavailable dependency and does not report a successful test

### Requirement: Collect measurements that explain each test run
Each run SHALL report requested multiplier, actual generated and processed throughput, queue growth, stage P95/P99 latency, per-container CPU and memory, PostgreSQL query or lock pressure, and Courier progress over the same test window.

#### Scenario: A focused test completes
- **WHEN** the selected run duration ends
- **THEN** the result summarizes the collected measurements over that run window and distinguishes actual throughput from nominal generator pacing

### Requirement: Mark test runs for dashboard correlation
Each run SHALL persist a local summary containing its start and end timestamps, selected multiplier, and optional operator note, and SHALL create a Grafana annotation when an annotation endpoint and credentials are configured.

#### Scenario: Grafana annotation is configured
- **WHEN** a test run starts and ends with Grafana annotation settings available
- **THEN** the dashboard receives markers identifying the test interval and selected multiplier

#### Scenario: Grafana annotation is not configured
- **WHEN** a test run completes without Grafana annotation settings
- **THEN** the local summary still records the run interval and multiplier and the runner explicitly reports that no Grafana annotation was created

### Requirement: Scope high-resolution collection to load tests
The platform SHALL provide a load-test collection mode with a one-second Prometheus scrape interval and latency windows suitable for short controlled runs, while retaining the existing default collection settings outside that mode.

#### Scenario: Load-test collection is enabled
- **WHEN** a developer starts the platform in load-test mode
- **THEN** Prometheus collects at one-second intervals and the load-test dashboard uses shorter windows than the default five-minute latency views

#### Scenario: Normal monitoring is used
- **WHEN** the platform runs without load-test mode
- **THEN** its existing default scrape interval and dashboard behavior remain in effect
