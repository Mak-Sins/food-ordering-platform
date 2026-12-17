# Spec Delta

## ADDED Requirements

### Requirement: Canonical schema defines version 3 order messages
The platform repository MUST provide a separate machine-readable schema for version 3 orders that preserves the version 2 fields and fulfillment rules and adds a simulated destination for deliveries.

#### Scenario: Online delivery includes a simulated destination
- **WHEN** a version 3 order is ONLINE with DELIVERY fulfillment, a valid address, and `simulatedLocation` set to 1, 2, or 4 through 8
- **THEN** the version 3 schema accepts the order

#### Scenario: In-store delivery includes a simulated destination
- **WHEN** a version 3 order is IN_STORE with DELIVERY fulfillment, a valid address, and `simulatedLocation` set to 1, 2, or 4 through 8
- **THEN** the version 3 schema accepts the order

#### Scenario: In-store pickup does not require a simulated destination
- **WHEN** a version 3 IN_STORE order uses PICKUP fulfillment and has no delivery address or `simulatedLocation`
- **THEN** the version 3 schema accepts the order

#### Scenario: Invalid simulated destination is rejected
- **WHEN** a version 3 DELIVERY order omits `simulatedLocation`, uses a non-integer or a value outside 1 through 8, or uses restaurant location 3
- **THEN** the version 3 schema rejects the order

### Requirement: Canonical schema defines DeliveryRequested version 2 events
The platform repository MUST provide a separate machine-readable schema for `DeliveryRequested` version 2 events, retaining the version 1 envelope and adding a valid simulated destination.

#### Scenario: Valid version 2 delivery event matches the schema
- **WHEN** a version 2 event contains the required event metadata, valid address, and `simulatedLocation` from 1, 2, or 4 through 8
- **THEN** the canonical event schema accepts the event

#### Scenario: Invalid version 2 delivery destination is rejected
- **WHEN** a version 2 event omits `simulatedLocation`, uses a non-integer or a value outside 1 through 8, or uses location 3
- **THEN** the canonical event schema rejects the event

#### Scenario: Version 2 event rejects unknown envelope fields
- **WHEN** a version 2 event contains a field outside its defined event envelope
- **THEN** the canonical event schema rejects the event

### Requirement: Contract fixtures cover version 3 orders and version 2 delivery events
The platform repository MUST provide representative valid and invalid fixtures for order version 3 and `DeliveryRequested` version 2 so service repositories can verify compatibility.

#### Scenario: Valid fixtures pass their canonical schemas
- **WHEN** contract checks validate the valid version 3 order and version 2 event fixtures
- **THEN** every fixture conforms to its corresponding schema

#### Scenario: Invalid fixtures fail their canonical schemas
- **WHEN** contract checks validate the invalid version 3 order and version 2 event fixtures
- **THEN** every fixture is rejected by its corresponding schema
