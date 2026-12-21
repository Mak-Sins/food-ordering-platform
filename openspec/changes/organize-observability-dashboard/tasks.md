# Tasks

## 1. Organize existing dashboard panels

- [x] 1.1 Add collapsible Drivers, Deliveries, Performance, and Optimization rows to the existing dashboard while retaining the service-availability overview; verify the JSON parses and Grafana imports it with the existing dashboard UID and Prometheus datasource variable.
- [x] 1.2 Move existing state, delivery, order-flow, simulator, and RabbitMQ panels into the appropriate rows without changing their source metric semantics; verify every existing panel remains represented with its original query or an equivalent query.

## 2. Add performance and optimization views

- [ ] 2.1 After the Delivery metrics change is implemented and deployed, add P50/P95/P99 panels for driver selection, assignment, and database-operation histograms, plus successful-assignment throughput; verify the bucket and count series are scraped and the queries preserve bounded outcome/operation dimensions.
- [ ] 2.2 Add panels for currently exposed JVM/process CPU and memory series and existing RabbitMQ queue depth; verify each queried series exists at a scraped target, no container exporter is introduced, and no cache hit-ratio panel is shown without a cache metric source.
- [ ] 2.3 Correct panel titles and legends to preserve the meaning of Router downstream latency and Delivery driver-state labels; verify no panel implies physical courier duration or unsupported driver totals.

## 3. Document and integrate

- [ ] 3.1 Update the README's existing Prometheus and Grafana section with the four row categories, the new Delivery metric sources, the Delivery-before-dashboard order, and the dashboard import steps; verify the documented filenames and order match the repository.
- [ ] 3.2 Import the completed dashboard and verify all four rows, existing measurements, and new performance/optimization queries with a controlled assignment workload; verify empty histograms are shown as unavailable rather than zero latency.

## Workflow follow-up

- Implement and deploy `instrument-delivery-performance-metrics` in `delivery-service` before implementing or verifying task 2.1, and confirm its histogram series are scraped by Prometheus.
