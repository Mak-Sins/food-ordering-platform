# Spec Delta

## MODIFIED Requirements

### Requirement: Grafana can visualize the local metrics
The platform repository MUST provide a dashboard for service availability, order throughput and outcomes, delivery and driver activity, performance measurements, optimization signals, and RabbitMQ backlog. The dashboard MUST group relevant panels into Drivers, Deliveries, Performance, and Optimization rows and include instructions to connect the existing host Grafana service to Prometheus and import the dashboard.

#### Scenario: Developer opens the observability dashboard
- **WHEN** a developer configures Grafana to use the local Prometheus instance and imports the provided dashboard
- **THEN** the dashboard displays available service, order-flow, broker, delivery, and driver measurements in the four named category rows

#### Scenario: Delivery performance histograms are available
- **WHEN** Prometheus scrapes the deployed Delivery service with its performance histograms enabled
- **THEN** the Performance row displays P50, P95, and P99 driver-selection, assignment, and database-operation latency, while the Optimization row displays successful-assignment throughput derived from the assignment histogram

#### Scenario: A cache metric source does not exist
- **WHEN** no cache hit and miss metrics are exposed by a scraped service
- **THEN** the dashboard does not present a cache hit ratio as an available measurement

## ADDED Requirements

### Requirement: Dashboard panels preserve metric meaning
Dashboard panels MUST reuse existing time series when their semantics match and MUST NOT present a related metric as a different business measurement or create duplicate raw metric families in the platform repository.

#### Scenario: Router downstream latency is displayed
- **WHEN** the dashboard displays `food_order_delivery_duration_seconds`
- **THEN** the panel identifies it as Router-to-order-service delivery latency and not physical courier delivery duration

#### Scenario: Existing driver state gauges are displayed
- **WHEN** the dashboard displays Delivery driver-state measurements
- **THEN** it preserves the source state labels and does not infer unavailable active, inactive, available, or busy totals

### Requirement: Optimization panels use existing resource and broker measurements
The Optimization row MUST display available JVM or process CPU and memory measurements from currently scraped services, along with existing RabbitMQ queue-depth measurements, without requiring container-exporter infrastructure.

#### Scenario: Resource and queue measurements are scraped
- **WHEN** the dashboard is imported and Prometheus has scraped the existing process or JVM and RabbitMQ metrics
- **THEN** the Optimization row displays those measurements using their existing series
