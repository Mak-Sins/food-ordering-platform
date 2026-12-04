# Design

## Context

The platform Git repository is initialized and has an OpenSpec root, but contains no application or infrastructure files yet. The master food-ordering plan at the parent workspace defines the order envelope, RabbitMQ/PostgreSQL ownership, and implementation sequence. This change establishes the platform-owned contract and local infrastructure before runtime service implementation begins.

## Goals / Non-Goals

**Goals:**

- Provide one discoverable canonical JSON Schema and reusable valid/invalid fixtures for the four service repositories.
- Make RabbitMQ and PostgreSQL available as an isolated, persistent local integration environment.
- Keep each Order Service's database credentials and logical data separate, even when both databases use one local PostgreSQL container.
- Document how developers start and configure the local infrastructure and how operators inspect and manually redrive DLQ messages.

**Non-Goals:**

- Implement or containerize any runtime microservice.
- Include service build contexts in the initial infrastructure-only Compose setup; add them when cross-service integration is ready.
- Define production high availability, deployment, or load-test capacity from the single-node local environment.
- Implement Prometheus/Grafana, Redis, or graceful shutdown.

## Decisions

### Canonical order contract

Keep the JSON Schema and shared valid/invalid fixtures in a platform-owned `contracts/` area. The schema defines the existing `schemaVersion: 1` envelope: UUID `orderId`, `ONLINE` or `IN_STORE` `orderType`, ISO-8601 `submittedAt`, and a non-empty `items` array whose entries have a non-empty `productId` and positive integer `quantity`. Use fixtures in each service's compatibility tests rather than introducing a shared Java library; this keeps independently versioned services from acquiring a runtime dependency on the platform repository.

Version future incompatible message changes through the envelope's `schemaVersion` and update the platform schema and fixtures as the canonical compatibility source. Do not silently change version 1 semantics while adding a new version.

### Local infrastructure Compose

Start with one platform `compose.yaml` containing separate RabbitMQ and PostgreSQL containers on a private Compose network. Use health checks and named volumes so startup is observable and local broker/database state persists across container recreation. Expose only ports needed for local development.

Use one PostgreSQL server for local convenience, but initialize two isolated logical databases and service-specific credentials for the Online and In-Store Order Services. Runtime services connect only to their own database. The production deployment may use separate PostgreSQL instances without changing this ownership boundary.

Create the local databases and roles from a platform-owned initialization script. Read local credentials from an untracked `.env` file and provide a `.env.example` containing variable names and safe placeholder values; never commit usable credentials.

Keep the initial Compose file infrastructure-only. Once runtime repositories are available, extend it with sibling build contexts for the four applications and validate the complete stack; do not make platform infrastructure depend on service folders before those services are ready.

### Local operations and DLQ documentation

Document the exact local startup command, required local configuration, health checks, and how the contract fixtures are used. Document DLQ inspection and manual redrive against the queue and exchange names selected by the Router implementation; avoid duplicating or inventing broker topology in the platform documentation before that configuration is established.

The Router repository owns queue, exchange, routing-key, and DLQ names. Platform operating documentation refers to those configured values and describes a manual inspection/redrive procedure without defining a competing topology.

## Risks / Trade-offs

- **A canonical schema can drift from service validators** -> Keep representative fixtures in the platform repo and require each service's compatibility tests to consume them.
- **One local PostgreSQL container can be mistaken for shared database ownership** -> Create separate databases and credentials and verify connection isolation.
- **Persisted local volumes can preserve stale development state** -> Document how to inspect/reset named volumes without implying that reset is safe for production data.
- **Infrastructure-only Compose cannot demonstrate full order flow** -> Extend it with sibling service builds and run end-to-end checks in a later integration task.
- **DLQ procedure depends on Router topology** -> Keep topology ownership in the Router repository and document against its configured values; validate the procedure during integration.

## Migration Plan

There is no existing platform infrastructure or order data to migrate. Add the contract and fixtures, then the infrastructure-only Compose setup and operating documentation. Start RabbitMQ and PostgreSQL and verify health, persistence, and database isolation. Later integration work adds service containers without changing the contract or database ownership.

