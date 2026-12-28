# Food Ordering Platform

This repository owns the shared order contract and the local Docker Compose environment for RabbitMQ, PostgreSQL, and the sibling runtime services. MongoDB is retained only as an opt-in source for Delivery's one-time migration and recovery.

## Run the local stack

Requirements: Docker Desktop with Docker Compose. Node.js/npm is needed only for optional contract-fixture validation. The platform and all four service repositories must be sibling folders:

```text
food-ordering-platform/
router-service/
online-order-service/
in-store-order-service/
order-generator/
delivery-service/
courier-simulation/
```

From the platform repository root, create `.env` if needed and replace the example passwords with local-only values:

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
notepad .env
```

`.env` is ignored by Git. Do not commit credentials. The Order Services and Delivery use separate PostgreSQL databases and users. MongoDB is excluded from normal startup.

On a fresh `postgres_data` volume, PostgreSQL automatically runs the initialization script and creates the isolated databases, application and monitoring roles, and `pg_stat_statements` extensions. For an existing PostgreSQL volume, the init script is not run automatically. Add the three `DELIVERY_*` variables and both `POSTGRES_MONITORING_*` variables from `.env.example` to `.env`, and set local-only passwords. Then restart PostgreSQL so the `pg_stat_statements` preload setting takes effect and provision the roles and extensions:

```powershell
docker compose up -d postgres
docker compose exec -T postgres sh /docker-entrypoint-initdb.d/10-create-order-databases.sh
```

Provisioning is idempotent and leaves existing database contents intact. For an existing MongoDB-backed installation, do not start Delivery or the Courier Simulator against PostgreSQL until the migration below has completed and been verified.

### One-time MongoDB migration and cutover

Run this procedure from the platform repository during a maintenance window. It keeps RabbitMQ available so queued delivery requests are retained. The migration reads the existing MongoDB replica set and writes to the dedicated Delivery PostgreSQL database; it does not delete MongoDB data.

Stop every Delivery and Courier Simulator instance, then stop MongoDB before taking a filesystem-level backup. Do not stop RabbitMQ:

```powershell
docker compose --profile migration stop delivery-service courier-simulator
docker compose --profile migration stop mongodb
```

Resolve the existing Compose-managed MongoDB volume and save a verified archive outside the repository and Compose volumes:

```powershell
$mongoVolumes = @(docker volume ls `
  --filter "label=com.docker.compose.project=food-ordering-platform" `
  --filter "label=com.docker.compose.volume=mongodb_data" `
  --format "{{.Name}}")
if ($LASTEXITCODE -ne 0 -or $mongoVolumes.Count -ne 1) {
  throw "Expected exactly one existing food-ordering-platform MongoDB volume."
}

$backupDirectory = Join-Path $env:USERPROFILE "delivery-migration-backups"
New-Item -ItemType Directory -Force -Path $backupDirectory | Out-Null
$backupName = "delivery-mongodb-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".tar.gz"
docker run --rm `
  --mount "type=volume,src=$($mongoVolumes[0]),dst=/source,readonly" `
  --mount "type=bind,source=$backupDirectory,target=/backup" `
  alpine:3.21 sh -c "tar -czf '/backup/$backupName' -C /source . && tar -tzf '/backup/$backupName' > /dev/null"
if ($LASTEXITCODE -ne 0) {
  throw "MongoDB volume backup or archive verification failed."
}
Get-Item (Join-Path $backupDirectory $backupName) | Select-Object Name, Length
```

Ensure PostgreSQL has the Delivery database provisioned as described above. Start PostgreSQL and the MongoDB source, then run the one-shot migration:

```powershell
docker compose --profile migration up -d --wait postgres mongodb
docker compose --profile migration run --rm delivery-migration
```

The migration command waits for PostgreSQL health and for `mongodb-init` to finish configuring the replica set. It runs with `--spring.profiles.active=migration` and `--delivery.migration.execute=true`; it does not start the normal Delivery or Courier services.

Proceed only if the command exits successfully and its logs contain `MongoDB migration verified` with counts for all four collections (`drivers`, `deliveries`, `simulator_dispatch`, and `driver_transitions`). A conflict, failed command, or count/state mismatch means **do not cut over**. The migration rolls back its PostgreSQL transaction on failure; retain the MongoDB source and backup, investigate, and rerun only when safe.

Once PostgreSQL is provisioned—and, for a legacy MongoDB-backed installation, migration verification succeeds—stop MongoDB without removing its volume, then start the standard stack. The default profile uses PostgreSQL for Delivery and does not start MongoDB:

```powershell
docker compose --profile migration stop mongodb
docker compose up --build -d --wait
docker compose ps
```

Check the readiness endpoints below before resuming normal activity. Keep `mongodb_data` and the verified archive as recovery sources until the cutover is accepted. Before PostgreSQL has accepted new application writes, a failed cutover can return to the previous MongoDB-backed application version. After PostgreSQL has accepted writes, do not switch back to stale MongoDB data; preserve PostgreSQL and reconcile forward. Never use `docker compose down --volumes` during migration or recovery.

To also start the Order Generator, which continuously creates orders every five seconds by default, enable the `demo` profile:

```powershell
docker compose --profile demo up --build -d --wait
docker compose --profile demo ps
```

The demo exposes the Order Generator rate-control API on host port `8091`.
Choose one multiplier with a `PUT` request from PowerShell:

```powershell
# 1x: nominally one order every 5 seconds
curl.exe --request PUT --header "Content-Type: application/json" --data '{"multiplier":1}' http://localhost:8091/control/generation-rate

# 5x: nominally one order every second
curl.exe --request PUT --header "Content-Type: application/json" --data '{"multiplier":5}' http://localhost:8091/control/generation-rate

# 10x: nominally two orders per second
curl.exe --request PUT --header "Content-Type: application/json" --data '{"multiplier":10}' http://localhost:8091/control/generation-rate

# 50x: nominally ten orders per second
curl.exe --request PUT --header "Content-Type: application/json" --data '{"multiplier":50}' http://localhost:8091/control/generation-rate
```

Run only the command for the rate you want; each request replaces the current
multiplier. The response reports the selected multiplier and nominal interval,
for example `{"multiplier":50,"intervalMillis":100}`. Generation remains
sequential, so RabbitMQ publish latency and retries can reduce the actual rate.
The multiplier returns to 1x when the generator restarts.

Stop the generator without stopping the rest of the demo:

```powershell
docker compose --profile demo stop order-generator
```

#### Focused load-test runner

Use the runner once for one supported multiplier and a bounded duration. The
default duration is five minutes, with a maximum of one hour:

```powershell
powershell -NoProfile -File .\scripts\run-load-test.ps1 -Multiplier 30 -DurationSeconds 300
```

Supported multipliers are `1`, `5`, `10`, `20`, `30`, `40`, and `50`. The
runner first checks Docker Compose, the required demo services, Prometheus,
and the generator metrics endpoint. It sets 1x before the run, applies the
selected multiplier once, waits for the bounded duration, and resets to 1x in
a `finally` path. A normal exit or interruption leaves the generator at 1x.
It does not alter or delete databases, queues, or Prometheus data.
Each run saves a timestamped JSON summary under `load-test-results/` containing
the selected multiplier, timestamps, actual generator and delivery throughput,
queue start/end/delta values, stage P95/P99 latency, resource maxima, database
pressure, and Courier progress. Missing metrics are recorded explicitly as
`missing`; they are never presented as successful zero measurements.

Grafana annotations are optional. Set environment variables before running the
script; no credentials are written to repository files or the JSON summary:

```powershell
$env:GRAFANA_URL="http://127.0.0.1:3000"
$env:GRAFANA_SERVICE_ACCOUNT_TOKEN="grafana-service-account-token"

# Start/end annotations use "load-test" and "<multiplier>x" tags.
powershell -NoProfile -File .\scripts\run-load-test.ps1 -Multiplier 30 -DurationSeconds 300
```

Alternatively configure basic credentials with `GRAFANA_USERNAME` and
`GRAFANA_PASSWORD`. If URL or credentials are absent, or Grafana is unavailable,
the runner still saves the local summary and reports `not-configured` or
`failed` in `grafanaAnnotations`.

Run the focused parameter and reset-safety tests with Pester:

```powershell
Invoke-Pester -Script .\scripts\run-load-test.Tests.ps1
```

### Check readiness and observe orders

RabbitMQ's management UI is at <http://localhost:15672>; sign in with `RABBITMQ_USER` and `RABBITMQ_PASSWORD` from `.env`. The host ports are RabbitMQ `5672`, PostgreSQL `${POSTGRES_HOST_PORT}` (default `5433`), Router `8080`, Online Order Service `8081`, In-Store Order Service `8082`, Delivery `8083`, Courier Simulator `8090`, and Order Generator control API `8091` (demo profile only). The application ports are bound to localhost.

### MongoDB migration source

MongoDB and its `mongodb-init` replica-set initializer are in the opt-in `migration` profile and are not part of the normal stack. Use them only for the maintenance-window migration or deliberate recovery work. During migration, they are available on the private Compose network at `mongodb:27017`; MongoDB is not published for normal application use.

```powershell
docker compose --profile migration ps -a mongodb mongodb-init
docker compose --profile migration exec -T mongodb mongosh --quiet --eval "if (rs.status().myState !== 1) quit(1)"
```

The final command exits successfully only when the replica-set member is primary. The `mongodb_data` volume is retained after cutover as a recovery source; PostgreSQL is authoritative once Delivery starts accepting writes there.

Check application readiness from PowerShell with `curl.exe`:

```powershell
curl.exe --fail http://localhost:8080/actuator/health/readiness
curl.exe --fail http://localhost:8081/actuator/health/readiness
curl.exe --fail http://localhost:8082/actuator/health/readiness
curl.exe --fail http://localhost:8083/actuator/health/readiness
curl.exe --fail http://localhost:8090/health/ready
```

The Order Services' readiness checks include their isolated PostgreSQL databases. Router readiness checks RabbitMQ; downstream availability is handled by its delivery retry policy. After cutover, Delivery readiness checks PostgreSQL and RabbitMQ, not MongoDB. The Courier Simulator remains not ready until it obtains and reconciles a valid snapshot from healthy Delivery.

### Delivery and Courier Simulator

Delivery and the Courier Simulator are sibling repositories and must be checked out beside this platform repository:

```text
delivery-service/
courier-simulation/
```

In normal operation, Delivery uses its dedicated `DELIVERY_DB`, `DELIVERY_USER`, and `DELIVERY_PASSWORD` PostgreSQL settings plus the existing RabbitMQ credentials from `.env`. It calls `http://courier-simulator:8090` for simulator dispatch. The legacy MongoDB URI is supplied only to the one-shot migration service in the `migration` profile. Courier Simulator uses `http://delivery-service:8080` for snapshot, transition, deadline, and completion HTTP calls and does not receive database credentials.

The Courier health endpoints are:

- liveness: `http://localhost:8090/health/live`
- readiness: `http://localhost:8090/health/ready`
- Prometheus metrics: `http://localhost:8090/metrics`

Delivery metrics are at `http://localhost:8083/actuator/prometheus`. Delivery and Courier implementation prerequisites are:

- the Delivery service repository must include its Java 21 Dockerfile;
- the Courier Simulator repository must include its Go Dockerfile;
- the Delivery PostgreSQL migration must be verified before starting the normal Delivery service for an existing MongoDB-backed installation;
- PostgreSQL and RabbitMQ must be healthy before Delivery starts;
- Delivery must become healthy before Courier starts.

Courier is reconciled from Delivery only after it has obtained a valid snapshot. A `503` from `/health/ready` means reconciliation is incomplete or Delivery is unavailable; do not add local substitute state.

### Prometheus and Grafana

Prometheus starts with the normal Compose stack and retains its five-second scrape interval. Its UI is at <http://localhost:9090>; it scrapes RabbitMQ, the application services, container resources, and PostgreSQL over the Compose networks. Stop any host-launched `prometheus.exe` first to avoid a port conflict.

#### High-resolution load-test collection

For a focused run, use the load-test Compose overlay with the `demo` profile.
It switches Prometheus to one-second scrapes and adds one-minute P50/P95/P99
recording rules for the existing latency histograms and Order Generator. The
recorded percentiles need about one minute of samples to become available.
This mode adds monitoring overhead; use it for controlled tests rather than
normal operation.

```powershell
docker compose -f compose.yaml -f compose.load-test.yaml --profile demo up --build -d --wait
```

Stop the generator and restore Prometheus to its normal five-second
configuration without stopping the other services or deleting volumes:

```powershell
docker compose -f compose.yaml -f compose.load-test.yaml --profile demo stop order-generator
docker compose -f compose.yaml up -d prometheus
```

Use the base Compose file for the restore command; applying the overlay again
keeps one-second collection enabled. The dashboard's **Load Test** row uses
the one-minute recording rules when this overlay is active; those panels have
no data in normal mode.

#### No-index database experiment

The no-index benchmark uses an isolated PostgreSQL service and volume. It does
not replace or modify the normal `postgres` service or `postgres_data` volume.
The three order/delivery services are started with their explicit `no-index`
Spring profiles, and the PostgreSQL exporter is pointed at the benchmark database
containing the Online Order schema.

Start the no-index environment:

```powershell
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark up --build -d --wait
```

Render the configuration before startup and verify the expected database hosts:

```powershell
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark config
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark ps
```

The normal environment is run separately without `compose.no-index.yaml`:

```powershell
docker compose up --build -d --wait
```

Capture the indexed baseline only from an operator-run checkout of `master`.
Do not switch the current experiment branch or modify `master` as part of the
no-index measurement.

Verify the application tables before collecting benchmark results:

```powershell
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark exec -T postgres-no-index psql -U online_service -d online_orders -c "SELECT COUNT(*) AS application_indexes FROM pg_indexes WHERE schemaname = 'public' AND tablename IN ('orders', 'delivery_outbox');"
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark exec -T postgres-no-index psql -U in_store_service -d in_store_orders -c "SELECT COUNT(*) AS application_indexes FROM pg_indexes WHERE schemaname = 'public' AND tablename IN ('orders', 'delivery_outbox');"
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark exec -T postgres-no-index psql -U delivery_service -d delivery -c "SELECT COUNT(*) AS application_indexes FROM pg_indexes WHERE schemaname = 'public' AND tablename IN ('deliveries', 'drivers', 'simulator_dispatch', 'driver_transitions', 'driver_daily_completions');"
```

Each command must report `0`. PostgreSQL system and migration-history tables are
not application tables.

To dispose of only the no-index experiment, stop and remove this Compose
service, then remove its explicitly named volume:

```powershell
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark stop postgres-no-index
docker compose -f compose.yaml -f compose.no-index.yaml --profile no-index-benchmark rm -f postgres-no-index
docker volume rm food-ordering-platform_postgres_no_index_data
```

Do not use a broad `down --volumes` command for this experiment. This disposal
sequence leaves `postgres_data`, `prometheus_data`, RabbitMQ, and other normal
named volumes intact.

#### Container and database exporters

The normal stack starts the Docker Engine stats exporter, its API proxy, and
`postgres_exporter`; no extra profile is needed. The Telegraf exporter reads
per-container CPU, memory, and throttling data from Docker and labels each
series with its Compose service and project. The Caddy proxy is the only
service mounted to the Docker socket. It allows only `GET`/`HEAD` requests
for Docker API ping/version negotiation, daemon info, container listing,
inspection, and stats; it rejects log reads and all write requests. The
proxy and exporter are private to their Compose networks, and neither
publishes a host port.

Set `POSTGRES_MONITORING_USER` and `POSTGRES_MONITORING_PASSWORD` in the
ignored local `.env` using local-only credentials. The monitoring role is
granted `pg_monitor` and connection access only to the three service
databases. PostgreSQL query statistics are keyed by database and query ID;
Prometheus receives neither raw SQL text nor query parameter values.
The exporter also exposes `pg_lock_waits_waiting{datname}`, a count of
sessions whose `wait_event_type` is `Lock`; this is distinct from total lock
counts and should be used to identify sessions blocked on locks.

In Prometheus, open **Status > Targets** and verify the
`docker-container-exporter` and `postgres-exporter` jobs are `UP`. Example
queries include `docker_container_cpu_usage_percent`,
`docker_container_mem_usage`, `docker_container_cpu_throttling_throttled_periods`,
`pg_up`, `pg_stat_statements_calls_total`, and `pg_lock_waits_waiting`.
The lock-waiter query uses the extended-query configuration deprecated by
postgres_exporter v0.17.1; keep that exporter pinned until migrating the
custom query to a dedicated SQL exporter or a built-in collector.

To connect the existing Grafana Windows service:

1. Open <http://localhost:3000>, add a **Prometheus** data source, and set its server URL to `http://127.0.0.1:9090`. Save and test the connection.
2. In Grafana, open **Dashboards** and choose **Import**. Upload [food-ordering-overview.json](./grafana/dashboards/food-ordering-overview.json), select the Prometheus data source when prompted, and import the dashboard.

The dashboard keeps one overview and organizes panels into nine collapsible
rows: **Drivers**, **Deliveries**, **Performance**, **Latency**, **Database**,
**Broker**, **Resources**, **Optimization**, and **Load Test**. Service
availability remains above the rows. Label selectors keep percentile panels
focused, and each comparison shows P50/P95/P99. Container resource panels are
filtered by the **Compose project** selector.

The Router and both Order Service repositories expose Prometheus metrics through `/actuator/prometheus`. Their targets should be `UP` when running images built from those instrumented service sources. Order-flow panels show data after orders have been processed; the normal Compose stack does not generate orders, so start the `demo` profile when you want continuous sample traffic.

Delivery is scraped at `delivery-service:8080/actuator/prometheus`, and the
Courier Simulator is scraped at `courier-simulator:8090/metrics`. In
Prometheus, open **Status > Targets** and verify the `delivery-service` and
`courier-simulator` jobs are `UP`. You can also query the metrics directly:

```powershell
curl.exe --fail http://localhost:8083/actuator/prometheus
curl.exe --fail http://localhost:8090/metrics
```

The dashboard includes:

- Delivery and Courier service availability;
- Delivery event-intake and simulator-dispatch outcomes;
- delivery, driver, and assignment-work state gauges;
- Courier readiness, active workers, assignment timers, driver timers,
  transitions, and retry rates;
- existing RabbitMQ, order-flow, persistence, and latency measurements;
- P50/P95/P99 driver-selection, assignment, and database-query latency from
  the Delivery service;
- successful-assignment throughput;
- per-container CPU, memory, and CPU-throttling percentage;
- JVM heap/non-heap memory, GC pause-time rate, live threads, and Hikari
  active/pending connections by service;
- PostgreSQL connections by state, statement throughput/execution-time rate,
  and sessions waiting on locks;
- Order Generator throughput, failed publish outcomes, and load multiplier;
- seconds since the Courier Simulator last made progress;
- Delivery JVM/system CPU, JVM heap/non-heap memory, and Prometheus process
  memory.
- Driver total, active, inactive, available, and busy views derived from
  `delivery_driver_state`:
  - total: all driver-state gauges;
  - active: `GREEN` plus `YELLOW`;
  - inactive: `RED`;
  - available: `GREEN`;
  - busy: `YELLOW`.
- Delivery request, pending, failed-assignment, and completed counts;
- P50/P95/P99 physical delivery duration and assignment waiting time.

The Delivery performance panels depend on the
`instrument-delivery-performance-metrics` change in the sibling
`delivery-service` repository. Implement and deploy that change before using
these panels, then verify `driver_selection_duration_seconds`,
`delivery_assignment_duration_seconds`, and `db_query_duration_seconds`
appear in Prometheus. Cache-hit-ratio panels are intentionally omitted until
a cache and its metrics exist.

The lifecycle panels depend on the
`instrument-delivery-lifecycle-metrics` change in the sibling
`delivery-service` repository. Implement and deploy that change before using
the completed-delivery and duration panels, then verify
`deliveries_completed_total`, `delivery_duration_seconds`, and
`delivery_waiting_time_seconds` appear in Prometheus. The failed-delivery
panel means failed assignment attempts because Delivery has no persisted
failed-delivery status.

Delivery and Courier dashboard labels are bounded; they do not contain order,
driver, assignment, or event IDs.

Follow application logs:

```powershell
docker compose logs -f router-service online-order-service in-store-order-service
docker compose logs -f delivery-service courier-simulator
```

When the demo profile is active, follow generator logs separately:

```powershell
docker compose --profile demo logs -f order-generator
```

“Order Submitted” means RabbitMQ confirmed and routed the message; it does not mean an Order Service processed it. Confirm persistence by querying each isolated database:

```powershell
docker compose exec postgres psql -U online_service -d online_orders -c "SELECT order_id, order_type, submitted_at FROM orders ORDER BY submitted_at DESC LIMIT 10;"
docker compose exec postgres psql -U in_store_service -d in_store_orders -c "SELECT order_id, order_type, submitted_at FROM orders ORDER BY submitted_at DESC LIMIT 10;"
```

The Online Order Service uses `ONLINE_ORDER_DB`, `ONLINE_ORDER_USER`, and `ONLINE_ORDER_PASSWORD`; the In-Store Order Service uses the corresponding `IN_STORE_*` values. PostgreSQL administrator credentials are for local administration, not application connections.

### Verify a complete delivery order

Submit a V2 online delivery order to the Online Order Service with a valid
supported address:

```powershell
$body = @{
  schemaVersion = 2
  orderId = "22222222-2222-4222-8222-222222222221"
  orderType = "ONLINE"
  submittedAt = "2026-12-09T14:50:00Z"
  items = @(@{ productId = "burger-1"; quantity = 1 })
  fulfillmentType = "DELIVERY"
  deliveryAddress = @{
    city = "Beograd"
    streetName = "Teslina"
    houseNumber = 10
  }
} | ConvertTo-Json -Depth 5

Invoke-RestMethod -Method Post `
  -Uri "http://localhost:8081/api/v1/orders" `
  -ContentType "application/json" `
  -Body $body
```

The Online Order Service transaction inserts the order and a
`delivery_outbox` row. Its publisher then sends the canonical
`DeliveryRequested` event to RabbitMQ. Verify the outbox row and Delivery
workflow:

```powershell
docker compose exec postgres psql -U online_service -d online_orders `
  -c "SELECT event_id, order_id, status, attempts FROM delivery_outbox;"

curl.exe --fail http://localhost:8083/internal/v1/courier/snapshot
curl.exe --fail http://localhost:8083/actuator/prometheus
curl.exe --fail http://localhost:8090/metrics
```

After the assignment timer completes, the Delivery metrics should include
accepted event intake and one completed delivery or dispatched assignment.
Courier should report its readiness and bounded transition/retry metrics.

### Stop and reset

Stop and remove the normal stack while preserving the named data volumes:

```powershell
docker compose down
```

If the demo or migration profile was used, include the active profile when stopping/removing the stack:

```powershell
docker compose --profile demo down
docker compose --profile migration down
docker compose --profile demo --profile migration down
```

Inspect the active Compose project's volumes with:

```powershell
docker volume ls --filter label=com.docker.compose.project=food-ordering-platform
```

To deliberately erase all local broker and database data, including the retained MongoDB volume, run `docker compose --profile migration down --volumes` (or `docker compose --profile demo --profile migration down --volumes` if the demo was used). This is destructive and must only be used when all local data is disposable; never use it during migration or recovery, or against production data.

## Order contract

The platform publishes two separate order-message schemas:

- `contracts/order-v1.schema.json` preserves the original V1 order shape.
- `contracts/order-v2.schema.json` retains the V1 base fields and adds required
  `fulfillmentType` (`DELIVERY` or `PICKUP`) and an optional structured
  `deliveryAddress`. Online orders must be deliveries. Delivery orders require
  an address with a supported city, street name, and integer house number from
  1 through 50. In-store pickup orders may omit the address.

V2 fixtures are under `contracts/fixtures/v2/valid/` and
`contracts/fixtures/v2/invalid/`. Existing V1 fixtures remain under
`contracts/fixtures/valid/` and `contracts/fixtures/invalid/`. The schemas
validate order messages; they do not alter PostgreSQL tables. Keep producers
and consumers on V1 until their coordinated V2 support is deployed.

`DeliveryRequested` is a separate version-1 RabbitMQ event, not an order
payload. Its canonical schema is `contracts/delivery-requested-v1.schema.json`;
it contains event metadata and a delivery address, but not order items or
other order fields. Its valid and invalid fixtures are under
`contracts/fixtures/delivery-requested-v1/`. This contract does not implement
the Order Service outbox publishers or Delivery Service consumer.

From the repository root in PowerShell, run the following to validate every
fixture against its matching schema. The command succeeds only if valid
fixtures pass and invalid fixtures fail:

```powershell
function Test-OrderContractFixtures {
    param(
        [string]$Schema,
        [string]$ValidFixtures,
        [string]$InvalidFixtures
    )

    foreach ($fixture in Get-ChildItem -Path $ValidFixtures -Filter '*.json' -File) {
        & npm.cmd exec --yes --package=ajv-cli@5 --package=ajv-formats -- ajv validate -s $Schema -d $fixture.FullName -c ajv-formats
        if ($LASTEXITCODE -ne 0) {
            throw "Expected valid fixture to pass: $($fixture.FullName)"
        }
    }

    foreach ($fixture in Get-ChildItem -Path $InvalidFixtures -Filter '*.json' -File) {
        & npm.cmd exec --yes --package=ajv-cli@5 --package=ajv-formats -- ajv validate -s $Schema -d $fixture.FullName -c ajv-formats
        if ($LASTEXITCODE -eq 0) {
            throw "Expected invalid fixture to fail: $($fixture.FullName)"
        }
    }
}

Test-OrderContractFixtures -Schema 'contracts/order-v1.schema.json' -ValidFixtures 'contracts/fixtures/valid' -InvalidFixtures 'contracts/fixtures/invalid'
Test-OrderContractFixtures -Schema 'contracts/order-v2.schema.json' -ValidFixtures 'contracts/fixtures/v2/valid' -InvalidFixtures 'contracts/fixtures/v2/invalid'
Test-OrderContractFixtures -Schema 'contracts/delivery-requested-v1.schema.json' -ValidFixtures 'contracts/fixtures/delivery-requested-v1/valid' -InvalidFixtures 'contracts/fixtures/delivery-requested-v1/invalid'
```

## Dead-letter inspection and manual redrive

The Router repository is the source of truth for the input exchange, routing key, retry topology, and dead-letter queue. Use the values from the Router's active configuration; this platform repository intentionally does not define a competing topology.

1. Open the RabbitMQ management UI and select the configured dead-letter queue under **Queues and Streams**.
2. Inspect a message's original body and properties, especially `x-retry-count` and `x-failure-reason`. Use the queue's **Get messages** action with requeue enabled so inspection does not remove the message.
3. Resolve the cause and verify the message is valid for the Router's supported schema version and order type.
4. After resolving the cause, publish the original body to the configured input exchange using its configured routing key. Preserve `orderId`, message properties, and diagnostic headers as required by the Router's policy. Do not reset or discard `x-retry-count` unless the Router explicitly specifies how a manual redrive starts a new retry budget.
5. Verify the publication reached the intended route before removing the original DLQ message. If routing or publication cannot be confirmed, leave the original in the DLQ for investigation.

The original order ID should be retained during redrive so the Order Services' idempotency checks can protect against duplicate delivery.
