# Proposal

## Why

The current order contract does not distinguish delivery from pickup or carry
the delivery address required for driver matching. Version 2 adds those
fulfillment details while preserving the existing version-1 contract for
compatibility.

## What Changes

- Add a separate version-2 order JSON Schema; keep the version-1 schema
  unchanged.
- Require `fulfillmentType` to be `DELIVERY` or `PICKUP`. Online orders must
  use delivery; in-store orders may use either fulfillment type.
- Require a structured `deliveryAddress` for delivery orders with one of five
  supported Serbian cities, one of the agreed synthetic street names, and a
  house number from 1 through 50.
- Add representative valid and invalid V2 contract fixtures and document how
  to validate both schema versions.
- Add the separate version-1 `DeliveryRequested` event schema and fixtures;
  the event is a minimal RabbitMQ integration message, not an order payload.
- Keep `isPickedUp` and `pickedUpAt` out of the submitted order contract;
  they are service-owned pickup lifecycle state, not customer input.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `shared-order-contract`: Preserve V1 and define the V2 order shape,
  fulfillment rules, address constraints, and compatibility fixtures; define
  the canonical `DeliveryRequested` event shape and fixtures.

## Impact

- Adds `contracts/order-v2.schema.json` and V2 fixtures under
  `contracts/fixtures/`.
- Adds `contracts/delivery-requested-v1.schema.json` and versioned event
  fixtures under `contracts/fixtures/delivery-requested-v1/`.
- Updates the platform README's contract and validation instructions.
- Existing Router, Order Service, and Order Generator implementations remain
  unchanged in this scope and will need a separate coordinated update before
  V2 orders are published or accepted.
- Order Service outbox publishers, Delivery event consumption, and RabbitMQ
  topology remain outside this contract-only change.
