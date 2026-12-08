# observability Specification

## Purpose

Provides local metrics collection and visualization for the food-ordering platform so developers can observe service health, order processing outcomes, and broker backlogs while exercising the Compose stack.

## Requirements

### Requirement: Prometheus runs with the local platform
The platform Compose stack MUST run Prometheus and configure scrape targets for the Router, both Order Services, and RabbitMQ without requiring a separately launched Prometheus executable.

#### Scenario: Developer starts the platform stack
- **WHEN** a developer starts the default Compose stack
- **THEN** Prometheus starts with it and lists the Router, both Order Services, and RabbitMQ as configured scrape targets

#### Scenario: All service metrics endpoints are available
- **WHEN** the Router and both Order Services expose their specified metrics endpoints
- **THEN** Prometheus successfully scrapes all three services and RabbitMQ over the Compose network

### Requirement: Prometheus is locally accessible and retains samples
The Prometheus UI MUST be available on host loopback at port 9090, and collected time-series data MUST survive a Prometheus container restart.

#### Scenario: Prometheus restarts
- **WHEN** the Prometheus container is restarted without removing Compose volumes
- **THEN** previously collected time-series data remains queryable

### Requirement: Spring services expose scrapeable runtime metrics
The Router and both Order Services MUST expose Prometheus-format metrics for JVM and HTTP activity; the Order Services MUST also expose database connection-pool metrics.

#### Scenario: Prometheus scrapes a Spring service
- **WHEN** a service's repo-local instrumentation change has enabled its metrics endpoint and Prometheus scrapes it over the platform network
- **THEN** its runtime and applicable HTTP or database-pool measurements are available, while unrelated management endpoints remain unexposed

### Requirement: Order-flow metrics distinguish processing outcomes
The Router and Order Services MUST expose counters and duration measurements for order delivery and persistence outcomes, including routing type, retry and dead-letter outcomes, and created versus equivalent-replay persistence results.

#### Scenario: Order succeeds or is retried
- **WHEN** an order is delivered successfully, retried, dead-lettered, created, or accepted as an equivalent replay
- **THEN** the corresponding outcome and applicable order type or bounded failure category can be queried as a metric

### Requirement: Order metrics use bounded, non-identifying labels
Order-flow metric labels MUST use bounded categories and MUST NOT contain order identifiers, product identifiers, payload values, or other per-order data.

#### Scenario: Orders have distinct identifiers
- **WHEN** multiple orders with different identifiers produce the same order type and outcome
- **THEN** they contribute to the same metric series rather than creating identifier-specific series

### Requirement: RabbitMQ exposes order-queue metrics
Prometheus MUST be able to collect ready and unacknowledged message counts and consumer counts for the input, retry, and dead-letter queues.

#### Scenario: Broker backlog changes
- **WHEN** messages accumulate in or are consumed from an order queue
- **THEN** the corresponding queue depth, unacknowledged count, and consumer count are queryable in Prometheus

### Requirement: Grafana can visualize the local metrics
The platform repository MUST provide a dashboard for service availability, order throughput and outcomes, delivery latency, and RabbitMQ backlog, with instructions to connect the existing host Grafana service to Prometheus and import the dashboard.

#### Scenario: Developer opens the observability dashboard
- **WHEN** a developer configures Grafana to use the local Prometheus instance and imports the provided dashboard
- **THEN** the dashboard displays the available service, order-flow, and broker measurements
