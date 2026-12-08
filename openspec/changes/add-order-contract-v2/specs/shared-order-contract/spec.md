# Spec Delta

## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: Contract fixtures demonstrate schema compatibility
The platform repository MUST provide representative valid and invalid JSON fixtures for each supported order schema version so services can verify compatibility with the canonical schemas.

#### Scenario: Service contract checks use canonical fixtures
- **WHEN** a service runs its contract compatibility checks against the platform fixtures
- **THEN** valid fixtures pass and invalid fixtures fail schema validation

#### Scenario: Version 1 fixtures remain compatible
- **WHEN** a service validates the existing version 1 fixtures against the version 1 schema
- **THEN** the valid version 1 fixtures pass and the invalid version 1 fixtures fail

#### Scenario: Version 2 fixtures cover fulfillment rules
- **WHEN** a service validates the version 2 fixtures against the version 2 schema
- **THEN** valid delivery and pickup fixtures pass and invalid fulfillment or address fixtures fail
