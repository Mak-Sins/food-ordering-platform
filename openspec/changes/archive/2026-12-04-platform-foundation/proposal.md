# Proposal

## Why

The independently versioned services need one canonical order contract and a reproducible local environment that can be maintained without coupling either concern to a runtime service repository. Establishing these platform foundations first gives the service repositories a stable schema and a shared RabbitMQ/PostgreSQL integration target.

## What Changes

- Add the canonical versioned order JSON Schema and valid/invalid contract fixtures to the platform repository.
- Add local Docker Compose infrastructure for RabbitMQ and PostgreSQL, including isolated logical databases for the two Order Services.
- Document platform startup, configuration, contract validation, and manual DLQ inspection/redrive.
- Keep the Compose setup extensible for the sibling service repositories and later cross-service integration.

This change does not implement any runtime microservice.

## Capabilities

### New Capabilities

- `shared-order-contract`: Defines the canonical versioned order message schema and compatibility fixtures owned by the platform repository.
- `local-platform-environment`: Defines the reproducible local RabbitMQ and PostgreSQL environment and its documented operation.

### Modified Capabilities

None.

## Impact

Adds platform-owned schema and fixture files, local Docker Compose configuration for RabbitMQ and PostgreSQL, and platform setup/DLQ documentation. Runtime services will consume the contract and connect to this environment in later service-specific work.
