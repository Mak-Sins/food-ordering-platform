# Spec Delta

## MODIFIED Requirements

### Requirement: Prometheus runs with the local platform
The platform Compose stack MUST run Prometheus and configure scrape targets for the Router, both Order Services, Delivery, the Courier Simulator, and RabbitMQ without requiring a separately launched Prometheus executable.

#### Scenario: Developer starts the platform stack
- **WHEN** a developer starts the default Compose stack
- **THEN** Prometheus starts with it and lists the Router, both Order Services, Delivery, the Courier Simulator, and RabbitMQ as configured scrape targets

#### Scenario: All service metrics endpoints are available
- **WHEN** the Router, both Order Services, Delivery, and the Courier Simulator expose their specified metrics endpoints
- **THEN** Prometheus successfully scrapes those services and RabbitMQ over the Compose network

### Requirement: Spring services expose scrapeable runtime metrics
The Router, both Order Services, and Delivery MUST expose Prometheus-format metrics for JVM and HTTP activity; the Order Services MUST also expose database connection-pool metrics, and Delivery MUST expose its documented event-intake, delivery-state, driver-state, and simulator-dispatch metrics.

#### Scenario: Prometheus scrapes a Spring service
- **WHEN** a service's repo-local instrumentation change has enabled its metrics endpoint and Prometheus scrapes it over the platform network
- **THEN** its runtime and applicable HTTP, database-pool, or Delivery workflow measurements are available, while unrelated management endpoints remain unexposed

### Requirement: Grafana can visualize the local metrics
The platform repository MUST provide a dashboard for service availability, order throughput and outcomes, delivery latency, delivery event and simulator dispatch outcomes, delivery and driver states, assignment work, and RabbitMQ backlog, with instructions to connect the existing host Grafana service to Prometheus and import the dashboard.

#### Scenario: Developer opens the observability dashboard
- **WHEN** a developer configures Grafana to use the local Prometheus instance and imports the provided dashboard
- **THEN** the dashboard displays available service, order-flow, delivery workflow, and broker measurements
