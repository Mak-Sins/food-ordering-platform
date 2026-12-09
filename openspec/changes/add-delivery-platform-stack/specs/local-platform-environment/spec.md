# Spec Delta

## MODIFIED Requirements

### Requirement: Compose provides local broker and database services
The platform Compose configuration MUST provide RabbitMQ, PostgreSQL, and MongoDB as separate services on a private network, with health checks and persistent named volumes. MongoDB MUST run as a single-node replica set suitable for Delivery's transactional persistence.

#### Scenario: Local infrastructure starts healthy
- **WHEN** a developer starts the platform infrastructure using the documented Compose command
- **THEN** RabbitMQ and PostgreSQL become healthy, MongoDB's replica set is initialized and healthy, and their data is stored in named volumes

### Requirement: Compose starts the local order-processing services
The platform Compose configuration MUST build and run the Router, both Order Services, Delivery, and the Courier Simulator alongside RabbitMQ, PostgreSQL, and MongoDB on the local network, using configured service-specific databases, broker credentials, and internal service addresses.

#### Scenario: Developer starts the core application stack
- **WHEN** a developer runs `docker compose up --build` from the platform repository with the required sibling service repositories available and a configured `.env`
- **THEN** RabbitMQ, PostgreSQL, MongoDB, the Router, the Online Order Service, the In-Store Order Service, Delivery, and the Courier Simulator start and can communicate using Compose service names

### Requirement: Platform documentation enables local operation
The platform repository MUST document local startup, required configuration, how to start the core application stack and opt-in order-generation demo, procedures to inspect and manually redrive dead-lettered messages, and the delivery stack's prerequisites and health checks.

#### Scenario: Developer follows local setup instructions
- **WHEN** a developer follows the documented platform startup instructions
- **THEN** the local broker and databases can be started and configured as described

#### Scenario: Operator follows DLQ instructions
- **WHEN** an operator follows the documented DLQ procedure
- **THEN** the operator can inspect a dead-lettered message and manually redrive it after resolving its failure cause

#### Scenario: Developer follows the full-stack demo instructions
- **WHEN** a developer follows the documented demo instructions
- **THEN** generated orders can be observed in the correct Order Service database

#### Scenario: Developer starts the delivery stack
- **WHEN** a developer follows the documented configuration and startup instructions with the Delivery and Courier Simulator repositories available
- **THEN** MongoDB replica-set health, Delivery readiness, Courier Simulator readiness, and Prometheus scrape status can be checked as documented

## ADDED Requirements

### Requirement: Compose configures Delivery's persistence and simulator dependencies
The platform Compose configuration MUST connect Delivery to the MongoDB replica set and RabbitMQ using the service's documented configuration, and connect it to the Courier Simulator over the private Compose network. The Courier Simulator MUST communicate with Delivery over HTTP and MUST NOT receive MongoDB connection configuration.

#### Scenario: Delivery connects to its runtime dependencies
- **WHEN** the Delivery container starts in the platform Compose environment
- **THEN** its MongoDB URI identifies the initialized replica set, its RabbitMQ settings identify the platform broker, and its simulator URL identifies the Courier Simulator by its Compose service name

#### Scenario: Simulator communicates only through Delivery's HTTP API
- **WHEN** the Courier Simulator container starts in the platform Compose environment
- **THEN** its Delivery URL identifies the Delivery service by its Compose service name and it has no MongoDB connection configuration
