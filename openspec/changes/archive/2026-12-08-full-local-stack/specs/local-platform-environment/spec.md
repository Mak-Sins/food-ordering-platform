# Spec Delta

## ADDED Requirements

### Requirement: Compose starts the local order-processing services
The platform Compose configuration MUST build and run the Router and both Order Services alongside RabbitMQ and PostgreSQL on the local network, using the configured service-specific databases and broker credentials.

#### Scenario: Developer starts the core application stack
- **WHEN** a developer runs `docker compose up --build` from the platform repository with the sibling service repositories available and a configured `.env`
- **THEN** RabbitMQ, PostgreSQL, the Router, the Online Order Service, and the In-Store Order Service start and can communicate using Compose service names

### Requirement: Order generation is opt-in
The platform Compose configuration MUST start the Order Generator only when the `demo` profile is enabled.

#### Scenario: Developer starts the stack without order generation
- **WHEN** a developer runs `docker compose up --build` without enabling profiles
- **THEN** the application stack starts without the Order Generator producing orders

#### Scenario: Developer starts the order-generation demo
- **WHEN** a developer runs `docker compose --profile demo up --build`
- **THEN** the Order Generator starts on the Compose network and publishes orders to the Router

### Requirement: Generated orders persist in their matching databases
Orders processed through the local Compose stack MUST be persisted only in the database owned by the Order Service selected by the order type.

#### Scenario: Online and in-store orders are processed
- **WHEN** valid `ONLINE` and `IN_STORE` orders are published through the Router
- **THEN** the Online Order Service persists the `ONLINE` order in its database and the In-Store Order Service persists the `IN_STORE` order in its database

## MODIFIED Requirements

### Requirement: Platform documentation enables local operation
The platform repository MUST document local startup, required configuration, how to start the core application stack and opt-in order-generation demo, and procedures to inspect and manually redrive dead-lettered messages.

#### Scenario: Developer follows local setup instructions
- **WHEN** a developer follows the documented platform startup instructions
- **THEN** the local broker and database services can be started and configured as described

#### Scenario: Operator follows DLQ instructions
- **WHEN** an operator follows the documented DLQ procedure
- **THEN** the operator can inspect a dead-lettered message and manually redrive it after resolving its failure cause

#### Scenario: Developer follows the full-stack demo instructions
- **WHEN** a developer follows the documented demo instructions
- **THEN** generated orders can be observed in the correct Order Service database
