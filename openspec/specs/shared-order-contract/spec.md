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
The platform repository MUST provide representative valid and invalid JSON fixtures for each supported order schema version and the version 1 `DeliveryRequested` event so services can verify compatibility with the canonical schemas.

#### Scenario: Service contract checks use canonical fixtures
- **WHEN** a service runs its contract compatibility checks against the platform fixtures
- **THEN** valid fixtures pass and invalid fixtures fail schema validation

#### Scenario: Version 1 fixtures remain compatible
- **WHEN** a service validates the existing version 1 fixtures against the version 1 schema
- **THEN** the valid version 1 fixtures pass and the invalid version 1 fixtures fail

#### Scenario: Version 2 fixtures cover fulfillment rules
- **WHEN** a service validates the version 2 fixtures against the version 2 schema
- **THEN** valid delivery and pickup fixtures pass and invalid fulfillment or address fixtures fail

#### Scenario: DeliveryRequested fixtures cover the event contract
- **WHEN** a service validates the version 1 delivery-event fixtures against the canonical event schema
- **THEN** valid event fixtures pass and invalid metadata, address, or envelope fixtures fail

### Requirement: Canonical schema defines version 2 order messages
The platform repository MUST provide a separate machine-readable schema for version 2 orders while preserving version 1. Version 2 MUST retain the existing order fields, require `fulfillmentType`, require a structured address for delivery, and enforce the supported fulfillment and address values.

#### Scenario: Online order is a delivery
- **WHEN** a version 2 order has `orderType: "ONLINE"`, `fulfillmentType: "DELIVERY"`, valid existing order fields, and a valid `deliveryAddress`
- **THEN** the version 2 schema accepts the order

#### Scenario: In-store delivery has an address
- **WHEN** a version 2 order has `orderType: "IN_STORE"`, `fulfillmentType: "DELIVERY"`, valid existing order fields, and a valid `deliveryAddress`
- **THEN** the version 2 schema accepts the order

#### Scenario: In-store pickup does not require a delivery address
- **WHEN** a version 2 order has `orderType: "IN_STORE"`, `fulfillmentType: "PICKUP"`, valid existing order fields, and no `deliveryAddress`
- **THEN** the version 2 schema accepts the order

#### Scenario: Online pickup is rejected
- **WHEN** a version 2 order has `orderType: "ONLINE"` and `fulfillmentType: "PICKUP"`
- **THEN** the version 2 schema rejects the order

#### Scenario: Delivery address values are constrained
- **WHEN** a version 2 delivery order has a city outside Beograd, Novi Sad, Niš, Kragujevac, and Subotica, a street outside Nigrutinova, Moskrijeva, Mikrijeva, Teslina, Ajnštajnova, Duleta Pacova, Maksimova, Babina, Dedina, Ćalova, Kevina, Kevina Pantera, and Lebronova, or a non-integer house number outside 1–50
- **THEN** the version 2 schema rejects the order

#### Scenario: Pickup lifecycle fields are not required customer input
- **WHEN** a client submits a valid version 2 order without `isPickedUp` or `pickedUpAt`
- **THEN** the version 2 schema accepts the order without requiring those service-owned lifecycle fields

### Requirement: Canonical schema defines DeliveryRequested version 1 events
The platform repository MUST provide a separate machine-readable schema for version 1 `DeliveryRequested` events. Each event MUST require `eventVersion` equal to 1, `eventId`, `eventType` equal to `DeliveryRequested`, `orderId`, `requestedAt`, and `deliveryAddress`; IDs MUST be UUIDs, the timestamp MUST be an ISO-8601 date-time, and the address MUST use the supported city, street, and house-number values. The event schema MUST reject fields outside this minimal event envelope.

#### Scenario: Valid delivery event matches the canonical schema
- **WHEN** a version 1 event contains the required event fields and a valid delivery address
- **THEN** the canonical event schema accepts the event

#### Scenario: Invalid event metadata is rejected
- **WHEN** a delivery event has an unsupported event version or type, an invalid event or order ID, an invalid timestamp, or a missing required field
- **THEN** the canonical event schema rejects the event

#### Scenario: Invalid delivery address is rejected
- **WHEN** a delivery event has an unsupported city or street, or a house number that is not an integer from 1 through 50
- **THEN** the canonical event schema rejects the event

#### Scenario: Event envelope remains minimal
- **WHEN** a delivery event includes order items or any other field outside the event envelope
- **THEN** the canonical event schema rejects the event
