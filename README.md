# Food Ordering Platform

This repository owns the shared order contract and the local Docker Compose environment for RabbitMQ, PostgreSQL, MongoDB, and the sibling runtime services.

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

`.env` is ignored by Git. Do not commit credentials. The normal stack starts RabbitMQ, PostgreSQL, MongoDB, the Router, both Order Services, Delivery, and the Courier Simulator; it does not generate orders:

```powershell
docker compose up --build -d --wait
docker compose ps
```

For an existing `postgres_data` volume, PostgreSQL's initialization scripts do not run automatically. Add the Delivery database variables from `.env.example` to `.env` and set a local-only password, then provision the databases without replacing existing data:

```powershell
docker compose up -d postgres
docker compose exec -T postgres sh /docker-entrypoint-initdb.d/10-create-order-databases.sh
```

The provisioning script is safe to rerun; it creates missing roles and databases and leaves existing databases intact.

To also start the Order Generator, which continuously creates orders every five seconds by default, enable the `demo` profile:

```powershell
docker compose --profile demo up --build -d --wait
docker compose --profile demo ps
```

Stop the generator without stopping the rest of the demo:

```powershell
docker compose --profile demo stop order-generator
```

### Check readiness and observe orders

RabbitMQ's management UI is at <http://localhost:15672>; sign in with `RABBITMQ_USER` and `RABBITMQ_PASSWORD` from `.env`. The host ports are RabbitMQ `5672`, PostgreSQL `${POSTGRES_HOST_PORT}` (default `5433`), Router `8080`, Online Order Service `8081`, In-Store Order Service `8082`, Delivery `8083`, and Courier Simulator `8090`. The application ports are bound to localhost.

### MongoDB replica set

MongoDB is available only on the private Compose network at `mongodb:27017`; it is not published to the host. The `mongodb-init` one-shot service initializes the persistent `rs0` replica set and waits for its primary to become ready. Start and inspect MongoDB independently with:

```powershell
docker compose up -d mongodb mongodb-init
docker compose ps -a mongodb mongodb-init
docker compose exec -T mongodb mongosh --quiet --eval "if (rs.status().myState !== 1) quit(1)"
```

The final command exits successfully only when the replica-set member is primary. Normal `docker compose down` preserves the `mongodb_data` volume along with the other named volumes.

Check application readiness from PowerShell with `curl.exe`:

```powershell
curl.exe --fail http://localhost:8080/actuator/health/readiness
curl.exe --fail http://localhost:8081/actuator/health/readiness
curl.exe --fail http://localhost:8082/actuator/health/readiness
curl.exe --fail http://localhost:8083/actuator/health/readiness
curl.exe --fail http://localhost:8090/health/ready
```

The Order Services' readiness checks include PostgreSQL. Router readiness checks RabbitMQ; downstream availability is handled by its delivery retry policy. Delivery readiness includes MongoDB and RabbitMQ. The Courier Simulator remains not ready until it obtains and reconciles a valid snapshot from Delivery.

### Delivery and Courier Simulator

Delivery and the Courier Simulator are sibling repositories and must be checked out beside this platform repository:

```text
delivery-service/
courier-simulation/
```

Delivery uses the private `mongodb:27017` replica-set URI, the existing RabbitMQ credentials from `.env`, and `http://courier-simulator:8090` for simulator dispatch. Courier Simulator uses `http://delivery-service:8080` for snapshot, transition, deadline, and completion HTTP calls. It does not receive MongoDB configuration.

The Courier health endpoints are:

- liveness: `http://localhost:8090/health/live`
- readiness: `http://localhost:8090/health/ready`
- Prometheus metrics: `http://localhost:8090/metrics`

Delivery metrics are at `http://localhost:8083/actuator/prometheus`. Delivery and Courier implementation prerequisites are:

- the Delivery service repository must include its Java 21 Dockerfile;
- the Courier Simulator repository must include its Go Dockerfile;
- the `mongodb-init` service must initialize `rs0` before Delivery starts;
- Delivery must become healthy before Courier starts.

Courier is reconciled from Delivery only after it has obtained a valid snapshot. A `503` from `/health/ready` means reconciliation is incomplete or Delivery is unavailable; do not add local substitute state.

### Prometheus and Grafana

Prometheus starts with the normal Compose stack. Its UI is at <http://localhost:9090>; it scrapes RabbitMQ and the application targets over the private Compose network. Stop any host-launched `prometheus.exe` first to avoid a port conflict.

To connect the existing Grafana Windows service:

1. Open <http://localhost:3000>, add a **Prometheus** data source, and set its server URL to `http://127.0.0.1:9090`. Save and test the connection.
2. In Grafana, open **Dashboards** and choose **Import**. Upload [food-ordering-overview.json](./grafana/dashboards/food-ordering-overview.json), select the Prometheus data source when prompted, and import the dashboard.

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
- existing RabbitMQ, order-flow, persistence, and latency measurements.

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

Stop and remove the core stack while preserving the named data volumes:

```powershell
docker compose down
```

If the demo profile was used, include it when stopping/removing the stack:

```powershell
docker compose --profile demo down
```

Inspect the active Compose project's volumes with:

```powershell
docker volume ls --filter label=com.docker.compose.project=food-ordering-platform
```

To deliberately erase all local broker and database data, including MongoDB, run `docker compose down --volumes` (or `docker compose --profile demo down --volumes` if the demo was used). This is destructive and must only be used when the local data is disposable; never use it against production data.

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
