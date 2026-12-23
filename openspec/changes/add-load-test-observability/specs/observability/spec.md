# Spec Delta

## MODIFIED Requirements

### Requirement: Prometheus runs with the local platform
The platform Compose stack MUST run Prometheus and configure scrape targets for the Router, both Order Services, Delivery, Courier Simulator, RabbitMQ, container resources, and PostgreSQL statistics without requiring a separately launched Prometheus executable. The Order Generator MUST be scrapeable when its opt-in demo profile is running.

#### Scenario: Developer starts the platform stack
- **WHEN** a developer starts the default Compose stack
- **THEN** Prometheus starts with its configured service, broker, container-resource, and PostgreSQL scrape targets

#### Scenario: All service metrics endpoints are available
- **WHEN** the Router, both Order Services, Delivery, Courier Simulator, and the exporters expose their configured metrics endpoints
- **THEN** Prometheus successfully scrapes them over the Compose network

#### Scenario: Developer starts the order-generation demo
- **WHEN** the `demo` profile is enabled and the Order Generator is running
- **THEN** Prometheus can scrape its publisher metrics

### Requirement: Spring services expose scrapeable runtime metrics
The Router, both Order Services, and Delivery MUST expose Prometheus-format metrics for JVM and HTTP activity; services that use a database connection pool MUST also expose its connection-pool metrics.

#### Scenario: Prometheus scrapes a Spring service
- **WHEN** a service's repo-local instrumentation exposes its metrics endpoint and Prometheus scrapes it over the platform network
- **THEN** its runtime and applicable HTTP or database-pool measurements are available, while unrelated management endpoints remain unexposed

### Requirement: Grafana can visualize the local metrics
The platform repository MUST provide an importable Grafana dashboard for service availability, order throughput and outcomes, driver and delivery activity, latency, per-container resources, database health, and RabbitMQ backlog. The dashboard MUST group panels into focused categories and include instructions to connect the existing host Grafana service to Prometheus and import the dashboard.

#### Scenario: Developer opens the observability dashboard
- **WHEN** a developer configures Grafana to use the local Prometheus instance and imports the provided dashboard
- **THEN** the dashboard presents the available service, order-flow, broker, delivery, driver, resource, and database measurements in focused categories

#### Scenario: Latency histograms are available
- **WHEN** Prometheus has scraped a latency histogram for a selected service operation
- **THEN** its dedicated dashboard panel displays P50, P95, and P99 without unrelated operation or outcome series obscuring the comparison

## ADDED Requirements

### Requirement: Prometheus collects per-container resource measurements
The platform MUST expose queryable CPU usage, memory working set, and CPU throttling measurements for each application and infrastructure container.

#### Scenario: A container experiences resource pressure
- **WHEN** an application or infrastructure container consumes CPU or memory, or is CPU-throttled
- **THEN** Prometheus exposes measurements associated with that container so its resource behavior can be distinguished from other services

### Requirement: PostgreSQL query and contention measurements are available
The platform MUST expose PostgreSQL connection activity, lock waits, and query-level execution statistics by database without exposing credentials or query parameter values.

#### Scenario: A database query or lock wait contributes to a slowdown
- **WHEN** PostgreSQL has active or waiting connections, lock waits, or recorded query execution statistics
- **THEN** Prometheus provides bounded database-level measurements and query statistics that can identify expensive query patterns without exposing sensitive parameter values

### Requirement: JVM pressure measurements are visualized per service
The dashboard MUST provide separate JVM views for heap and non-heap memory, garbage-collection pauses, live threads, and pending database-pool connections for each applicable Java service.

#### Scenario: A Java service experiences runtime pressure
- **WHEN** JVM memory, garbage collection, thread use, or database-pool demand changes
- **THEN** the dashboard identifies the affected service and displays the corresponding runtime measurement
