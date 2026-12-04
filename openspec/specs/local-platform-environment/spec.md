# local-platform-environment Specification

## Purpose

Defines the local integration environment that lets independently developed services run against a consistent RabbitMQ and PostgreSQL setup.

## Requirements

### Requirement: Compose provides local broker and database services
The platform Compose configuration MUST provide RabbitMQ and PostgreSQL as separate services on a private network, with health checks and persistent named volumes.

#### Scenario: Local infrastructure starts healthy
- **WHEN** a developer starts the platform infrastructure using the documented Compose command
- **THEN** RabbitMQ and PostgreSQL become healthy and their data is stored in named volumes

### Requirement: Order service databases remain logically isolated
The local PostgreSQL environment MUST provide separate logical databases and credentials for the Online Order Service and In-Store Order Service.

#### Scenario: Each service connects to its own database
- **WHEN** either Order Service uses its configured local credentials
- **THEN** it connects to its own logical database and does not use the other service's database

### Requirement: Platform documentation enables local operation
The platform repository MUST document local startup, required configuration, and procedures to inspect and manually redrive dead-lettered messages.

#### Scenario: Developer follows local setup instructions
- **WHEN** a developer follows the documented platform startup instructions
- **THEN** the local broker and database services can be started and configured as described

#### Scenario: Operator follows DLQ instructions
- **WHEN** an operator follows the documented DLQ procedure
- **THEN** the operator can inspect a dead-lettered message and manually redrive it after resolving its failure cause
