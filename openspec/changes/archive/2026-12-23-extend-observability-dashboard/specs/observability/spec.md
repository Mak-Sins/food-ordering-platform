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

#### Scenario: Driver and delivery lifecycle metrics are available
- **WHEN** Prometheus has scraped the existing driver-state and delivery-event series plus the Delivery lifecycle series
- **THEN** the Drivers and Deliveries rows display the requested driver totals and delivery lifecycle measurements

## ADDED Requirements

### Requirement: Driver totals preserve source-state semantics
The Drivers row MUST derive total, active, inactive, available, and busy driver views from `delivery_driver_state` without inventing states or duplicate raw gauges.

#### Scenario: Driver states are present
- **WHEN** the dashboard reads `delivery_driver_state` labels
- **THEN** total is the sum of all states, active is `GREEN` plus `YELLOW`, inactive is `RED`, available is `GREEN`, and busy is `YELLOW`

### Requirement: Delivery lifecycle panels reuse existing and new series
The Deliveries row MUST derive requests, pending deliveries, and failed assignment attempts from existing series and MUST use the new completion and duration series for completed, physical-duration, and waiting-time views.

#### Scenario: Existing delivery series are available
- **WHEN** Prometheus has scraped `delivery_event_intake_total`, `delivery_delivery_state`, and `delivery_assignment_duration_seconds`
- **THEN** requests are derived from total event intake, pending is the `PENDING` state gauge, and failures are derived from assignment error observations

#### Scenario: Lifecycle histograms are available
- **WHEN** Prometheus has scraped `deliveries_completed_total`, `delivery_duration_seconds`, and `delivery_waiting_time_seconds`
- **THEN** the dashboard displays completed deliveries and P50, P95, and P99 for physical duration and assignment waiting time

### Requirement: Dashboard lifecycle views preserve metric meaning
Lifecycle panels MUST identify assignment failure as failed assignment attempts and MUST NOT present physical courier failure or duration unless the corresponding source series exists.

#### Scenario: A failure panel is displayed
- **WHEN** the dashboard displays the failed-delivery view
- **THEN** the panel identifies it as failed assignment attempts because Delivery has no persisted failed-delivery status

#### Scenario: A duration panel is displayed
- **WHEN** the dashboard displays physical delivery duration
- **THEN** it identifies the measurement as assignment-to-completion time and not Router-to-order-service latency
