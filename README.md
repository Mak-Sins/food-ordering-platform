# Food Ordering Platform

This repository owns the shared order contract and local RabbitMQ/PostgreSQL infrastructure. It does not contain the runtime services.

## Local setup

Requirements: Docker Desktop with Docker Compose and Node.js/npm for optional contract validation.

From the repository root, create a local environment file and replace the example passwords with local-only values:

```powershell
Copy-Item .env.example .env
```

`.env` is ignored by Git. Do not commit credentials. `POSTGRES_HOST_PORT` defaults to `5433` so the local PostgreSQL port can be changed if that port is already in use.

Start and check the infrastructure:

```powershell
docker compose up -d --wait
docker compose ps
```

Both `rabbitmq` and `postgres` should report `healthy`. RabbitMQ's management UI is at <http://localhost:15672>; sign in with `RABBITMQ_USER` and `RABBITMQ_PASSWORD` from `.env`.

From the host, connect to RabbitMQ at `localhost:5672` and PostgreSQL at `localhost:<POSTGRES_HOST_PORT>`. Containers attached to this Compose network use `rabbitmq:5672` and `postgres:5432`. The Online Order Service uses `ONLINE_ORDER_DB` and `ONLINE_ORDER_USER`; the In-Store Order Service uses `IN_STORE_ORDER_DB` and `IN_STORE_ORDER_USER`. Their passwords are service-specific. The PostgreSQL administrator credentials and database are for local administration, not application connections.

Useful operations:

```powershell
docker compose logs -f rabbitmq postgres
docker compose stop
docker compose down
```

`stop` and `down` preserve the named RabbitMQ and PostgreSQL data volumes. Inspect the active Compose project's volumes with:

```powershell
docker volume ls --filter label=com.docker.compose.project=food-ordering-platform
```

To deliberately erase all local broker and database data, run `docker compose down --volumes`. This is destructive and must only be used when the local data is disposable; never use it against production data.

## Order contract

The canonical schema is `contracts/order-v1.schema.json`. Valid and invalid compatibility examples are in `contracts/fixtures/`. Service repositories should validate their message handling against these fixtures rather than maintain divergent copies of the contract.

For example, validate a fixture with Ajv CLI and its date-time format support:

```powershell
npm.cmd exec --yes --package=ajv-cli@5 --package=ajv-formats -- ajv validate -s contracts/order-v1.schema.json -d contracts/fixtures/valid/online-order.json -c ajv-formats
```

Run the command for each fixture: valid examples should pass, while examples under `contracts/fixtures/invalid/` should fail validation.

## Dead-letter inspection and manual redrive

The Router repository is the source of truth for the input exchange, routing key, retry topology, and dead-letter queue. Use the exact values from the Router's active configuration; this platform repository intentionally does not define or guess them. The Router topology and redrive policy have not yet been implemented, so do not redrive messages until those values and the retry-count policy are available.

1. Open the RabbitMQ management UI and select the configured dead-letter queue under **Queues and Streams**.
2. Inspect a message's original body and properties, especially `x-retry-count` and `x-failure-reason`. Use the queue's **Get messages** action with requeue enabled so inspection does not remove the message.
3. Resolve the cause and verify the message is valid for the Router's supported schema version and order type.
4. Once the Router defines its redrive policy, publish the original body to the configured input exchange using its configured routing key. Preserve `orderId`, message properties, and diagnostic headers as required by that policy. Do not reset or discard `x-retry-count` unless the Router explicitly specifies how a manual redrive starts a new retry budget.
5. Verify the publication reached the intended route before removing the original DLQ message. If routing or publication cannot be confirmed, leave the original in the DLQ for investigation.

The original order ID should be retained during redrive so the Order Services' idempotency checks can protect against duplicate delivery.
