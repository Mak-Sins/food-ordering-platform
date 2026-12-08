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
- Keep `isPickedUp` and `pickedUpAt` out of the submitted order contract;
  they are service-owned pickup lifecycle state, not customer input.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `shared-order-contract`: Preserve V1 and define the V2 order shape,
  fulfillment rules, address constraints, and compatibility fixtures.

## Impact

- Adds `contracts/order-v2.schema.json` and V2 fixtures under
  `contracts/fixtures/`.
- Updates the platform README's contract and validation instructions.
- Existing Router, Order Service, and Order Generator implementations remain
  unchanged in this scope and will need a separate coordinated update before
  V2 orders are published or accepted.
- The `DeliveryRequested` event is a separate integration contract and is not
  defined by this order-schema change.
