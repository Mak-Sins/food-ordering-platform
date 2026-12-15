# Proposal

## Why

The delivery simulation needs a destination on its eight-location ring, but the current order and `DeliveryRequested` contracts contain only a physical address. Versioned contracts let the services exchange the simulated destination without changing the existing V1/V2 payload definitions.

## What Changes

- Add an order V3 schema that preserves the V2 order fields and adds `simulatedLocation` for delivery orders.
- Require the simulated location to be an integer from 1 through 8, excluding restaurant location 3; retain the physical address fields.
- Add `DeliveryRequested` event V2 with the same simulated location while preserving the V1 event schema.
- Add valid and invalid fixtures for the new order and event versions.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `shared-order-contract`: define order V3 and `DeliveryRequested` V2 while retaining the existing versioned contracts and fixtures.

## Impact

Contract schemas and fixtures under `contracts/`, plus contract documentation and validation tests. Router, Order Services, Delivery Service, and Order Generator consume or produce these contracts in their own repository changes.
