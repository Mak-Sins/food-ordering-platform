# Tasks

## 1. Broker and Prometheus Collection

- [x] 1.1 Enable RabbitMQ's Prometheus metrics endpoint without publishing its metrics port to the host; verify Prometheus can reach it over the Compose network and query queue and consumer metrics.
- [x] 1.2 Add the Prometheus Compose service, read-only scrape configuration, loopback-only host binding on port 9090, and persistent named volume; verify Compose configuration, Prometheus UI availability, the RabbitMQ target, and configured Spring-service targets.

## 2. Grafana Dashboard and Run Guide

- [x] 2.1 Add an importable dashboard JSON for service availability, order throughput/outcomes, delivery latency, and RabbitMQ backlog, and document the host Grafana data source and import steps; verify the JSON parses and the documented Prometheus URL matches the Compose port.

## 3. Platform Integration Verification

- [ ] 3.1 Build and start the platform stack, verify Prometheus retains samples across a container restart and RabbitMQ is scrapeable, and confirm all Spring-service jobs are configured; document that those targets become healthy only after their separate repo-local instrumentation changes.

> The Router and Order Service registry, endpoint, and business-metric code is intentionally outside this platform-repository change; implement it in separate repo-local changes, one service at a time.
