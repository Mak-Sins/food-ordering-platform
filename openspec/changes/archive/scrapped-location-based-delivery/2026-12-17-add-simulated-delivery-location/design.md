# Design

## Context

The platform owns separate JSON schemas for order V1/V2 and `DeliveryRequested` V1, with shared valid/invalid fixtures. See `proposal.md` for the motivation and `specs/shared-order-contract/spec.md` for the observable contract.

## Goals / Non-Goals

**Goals:**
- Keep the existing schemas immutable while defining the new delivery-location contract.
- Make the location constraints directly testable by every service repository.

**Non-Goals:**
- Replacing city/address fields with coordinates or a real map.
- Changing V1/V2 order or V1 event payloads.

## Decisions

- Add a separate order V3 schema based on V2. Add top-level `simulatedLocation` to DELIVERY orders only, constrained to the integer set 1, 2, 4, 5, 6, 7, 8. This rejects location 3 and keeps V2 clients/schema behavior unchanged.
- Add a separate `DeliveryRequested` V2 schema that retains the event V1 envelope and adds the same required location field. Keep event metadata, address, and unknown-field rules explicit.
- Add representative valid and invalid fixtures under the existing fixture organization and update contract documentation/tests to refer to all supported versions. Fixtures remain the source shared by independently built services.
- Retain the physical address unchanged; street and house number are not used to derive the simulated location.

## Risks / Trade-offs

- [Risk] Service validators can drift from the canonical schemas → Each repository's contract tests validate the shared fixtures; platform tests validate fixtures against the versioned schemas.
- [Risk] A client may send location 3 because it is a valid ring position → Encode the allowed values as an explicit enum and include a negative fixture.

## Migration Plan

Publish the new schemas and fixtures before enabling consumers or producers. Keep old schema files and fixtures available during rollout; order-service and Delivery cutover procedures are documented in their respective repository changes.
