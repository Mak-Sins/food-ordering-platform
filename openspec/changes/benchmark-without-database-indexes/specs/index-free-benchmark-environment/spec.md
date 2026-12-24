# Spec Delta

## Purpose

Provides an isolated and repeatable environment for comparing the platform's indexed database behavior with a zero-index benchmark while preserving the normal local environment.

## ADDED Requirements

### Requirement: No-index benchmark data is isolated
The platform MUST provide an opt-in no-index benchmark environment whose database storage is separate from the normal Compose database storage.

#### Scenario: Start the no-index benchmark
- **WHEN** a developer starts the no-index benchmark environment
- **THEN** the benchmark services use disposable database storage and cannot modify the normal PostgreSQL volume or its databases

#### Scenario: Start the default environment
- **WHEN** a developer starts the default Compose environment without opting into the benchmark
- **THEN** services use the existing indexed database configuration

### Requirement: Benchmark application tables contain no indexes
The no-index benchmark databases MUST contain no indexes on application data tables, including indexes created to implement primary-key or unique constraints.

#### Scenario: Verify a freshly initialized no-index database
- **WHEN** an operator checks the indexes on application data tables in the Online Order, In-Store Order, and Delivery benchmark databases
- **THEN** no application-table indexes are present, and the reported count is zero

### Requirement: Indexed and no-index runs are distinguishable
The platform MUST collect comparable load-test measurements for indexed and no-index runs and identify each result by its database variant.

#### Scenario: Save a no-index load-test result
- **WHEN** a no-index benchmark run completes
- **THEN** its saved summary identifies the `no-index` database variant and records the same configured workload and available latency, throughput, database, and resource measurements as an indexed run

#### Scenario: Query measurements for one database variant
- **WHEN** a developer views or queries benchmark metrics for one database variant
- **THEN** the selected measurements do not combine samples from the other database variant

### Requirement: Disposing of benchmark data preserves normal data
The platform MUST make disposal of no-index benchmark data an explicit operation scoped to the benchmark's database storage.

#### Scenario: Remove the no-index benchmark data
- **WHEN** a developer follows the documented disposal procedure
- **THEN** only the no-index benchmark database storage is removed and normal database data remains intact
