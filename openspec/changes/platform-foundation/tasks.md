# Tasks

## 1. Shared Order Contract

- [x] 1.1 Add the canonical version 1 JSON Schema under the platform `contracts/` area; verify it accepts the documented order envelope and rejects missing/invalid required fields and unsupported order types with a JSON Schema validator.
- [x] 1.2 Add valid online/in-store and invalid contract fixtures; verify each fixture's expected pass/fail result against the canonical schema.

## 2. Local RabbitMQ and PostgreSQL Infrastructure

- [x] 2.1 Add an infrastructure-only `compose.yaml` with RabbitMQ and PostgreSQL on a private network, health checks, and named volumes; verify `docker compose config` succeeds and both containers become healthy after startup.
- [x] 2.2 Add PostgreSQL initialization for separate Online and In-Store logical databases and service-specific credentials, with local values sourced from an untracked `.env` and safe placeholders in `.env.example`; verify each credential accesses only its assigned database from a fresh named volume.

## 3. Platform Operations and Verification

- [ ] 3.1 Document required configuration, startup/stop commands, health verification, volume persistence/reset cautions, and DLQ inspection/manual-redrive steps that reference the Router's configured topology; verify the startup instructions work from a clean platform checkout and the DLQ guidance matches the Router configuration when available.
- [ ] 3.2 Run the schema-fixture and infrastructure checks together; verify all contract fixtures have their expected outcomes and RabbitMQ/PostgreSQL are healthy with database access isolated.
