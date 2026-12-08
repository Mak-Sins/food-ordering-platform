# Proposal

## Why

The platform repository currently starts only RabbitMQ and PostgreSQL, so developers must manually build and launch each application container to observe the order flow. A Compose-managed stack will make the local system reproducible and easier to verify.

## What Changes

- Extend the platform Compose setup to build and run the Router and both Order Services alongside RabbitMQ and PostgreSQL.
- Add the Order Generator as an opt-in `demo` profile so the normal stack does not produce orders continuously; the demo profile can start the complete flow on demand.
- Document Compose startup, demo, health-check, log, persistence, and cleanup commands.
- Verify generated online and in-store orders reach only their corresponding PostgreSQL databases.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `local-platform-environment`: Extend the local Compose environment to include the runtime services and an opt-in order-generation demo.

## Impact

Updates the platform repository's `compose.yaml`, local environment configuration, and README. The setup continues to use the sibling service repositories and the existing RabbitMQ/PostgreSQL data volumes.
