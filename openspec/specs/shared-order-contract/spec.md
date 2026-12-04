# shared-order-contract Specification

## Purpose

Defines the canonical order message contract owned by the platform repository so independently implemented services can validate and exchange compatible order messages.

## Requirements

### Requirement: Canonical schema defines version 1 order messages
The platform repository MUST provide a machine-readable schema for version 1 order messages, including required fields, types, and allowed values.

#### Scenario: Valid online order matches the schema
- **WHEN** a version 1 order has a UUID `orderId`, `ONLINE` `orderType`, ISO-8601 `submittedAt`, and at least one item with a non-empty `productId` and positive integer `quantity`
- **THEN** the canonical schema accepts the order

#### Scenario: Valid in-store order matches the schema
- **WHEN** a version 1 order has a UUID `orderId`, `IN_STORE` `orderType`, ISO-8601 `submittedAt`, and at least one item with a non-empty `productId` and positive integer `quantity`
- **THEN** the canonical schema accepts the order

#### Scenario: Invalid order data is rejected
- **WHEN** a candidate order has a missing or invalid required field, unsupported `orderType`, empty items, empty `productId`, or non-positive/non-integer `quantity`
- **THEN** the canonical schema rejects the order

### Requirement: Contract fixtures demonstrate schema compatibility
The platform repository MUST provide representative valid and invalid JSON fixtures that can be used to verify service compatibility with the canonical schema.

#### Scenario: Service contract checks use canonical fixtures
- **WHEN** a service runs its contract compatibility checks against the platform fixtures
- **THEN** valid fixtures pass and invalid fixtures fail schema validation
