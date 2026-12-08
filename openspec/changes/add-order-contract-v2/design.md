# Design

## Context

The platform currently publishes one Draft-07 schema at
`contracts/order-v1.schema.json`. It requires `schemaVersion: 1`,
`orderId`, `orderType`, `submittedAt`, and `items`. The current valid and
invalid fixtures exercise only version 1. See `proposal.md` for motivation
and `specs/shared-order-contract/spec.md` for the contract requirements.

## Goals / Non-Goals

**Goals:**

- Add a versioned V2 contract without changing the meaning or validation of
  V1 orders.
- Define the order/fulfillment relationship and structured delivery-address
  constraints in a machine-readable schema.
- Provide fixtures that make V1 compatibility and V2 edge cases testable.

**Non-Goals:**

- Updating producers or consumers to emit or accept V2 in this change.
- Defining the separate `DeliveryRequested` event schema or its outbox.
- Defining pickup lifecycle updates such as `isPickedUp` and `pickedUpAt`.
- Deleting the V1 schema or its fixtures.

## Decisions

### Keep V1 and V2 as separate schema files

Leave `contracts/order-v1.schema.json` and its fixtures unchanged. Add
`contracts/order-v2.schema.json` with `schemaVersion` fixed to 2. This
preserves validation for existing messages and allows each service to adopt
V2 deliberately instead of silently changing V1 semantics.

V2 retains the V1 base fields and their existing UUID, timestamp, item,
product ID, and quantity constraints. Add required `fulfillmentType` with
values `DELIVERY` and `PICKUP`.

### Express fulfillment constraints with JSON Schema

Use Draft-07 conditional schemas:

- If `orderType` is `ONLINE`, require `fulfillmentType` to be `DELIVERY`.
- If `fulfillmentType` is `DELIVERY`, require `deliveryAddress`.
- If `orderType` is `IN_STORE`, accept either fulfillment type.
- A `PICKUP` order may omit `deliveryAddress`; if the address is provided, its
  shape and values are still validated.

Define `deliveryAddress` as an object requiring:

- `city`: one of Beograd, Novi Sad, Niš, Kragujevac, or Subotica.
- `streetName`: one of Nigrutinova, Moskrijeva, Mikrijeva, Teslina,
  Ajnštajnova, Duleta Pacova, Maksimova, Babina, Dedina, Ćalova, Kevina,
  Kevina Pantera, or Lebronova.
- `houseNumber`: an integer from 1 through 50, inclusive.

The city and street lists are intentionally not geographically cross-validated.
Do not add `isPickedUp` or `pickedUpAt` as submitted-order fields; they are
service-owned lifecycle state. Keep the existing schema's treatment of
unspecified additional properties rather than introducing a stricter
global rejection policy in this version change.

### Preserve fixtures and document version-specific validation

Keep the current V1 fixture set in place. Add separate V2 fixtures for online
delivery, in-store delivery, and in-store pickup, plus invalid cases for online
pickup, missing delivery address, unsupported city/street, out-of-range or
non-integer house number, and unsupported schema version. Use clear V2 names
so fixture validators select the matching schema.

Update the platform README to describe both schema files and provide a
version-specific validation command. Validate all V1 and V2 fixtures against
their matching schemas with the existing Ajv CLI and date-time format
support.

### Roll out V2 only after consumers support it

This change defines the contract; it does not switch the Order Generator or
Router to V2. Existing Router and Order Service validators currently support
V1. Keep generated and submitted traffic on V1 until a separate coordinated
change updates the producer, Router, and Order Services. The platform V2
schema and fixtures become the compatibility source for those later changes.

## Risks / Trade-offs

- **A V2 schema alone does not make existing services accept V2** -> Keep
  producers on V1 until all consumers are updated and compatibility-tested.
- **V1 and V2 fixture/schema mismatches can confuse service tests** -> Name
  versioned fixtures explicitly and document which schema validates them.
- **Synthetic street names do not correspond to their cities** -> Treat the
  values as a temporary test domain and do not infer geographic validity.
- **Draft-07 conditional keywords may be mishandled by validators** -> Run
  schema validation with the repository's existing Ajv tooling and
  date-time format plugin.

## Migration Plan

1. Add the V2 schema and versioned fixtures while leaving V1 files unchanged.
2. Update the platform README with separate validation commands for both
   versions.
3. Validate all fixtures against their corresponding schema and run strict
   OpenSpec validation.
4. In a later coordinated change, update producer and consumer services to
   accept V2, then enable V2 generation only after all required services are
   ready.

Rollback for this change is removing the new V2 schema, its V2 fixtures, and
the V2 README instructions; existing V1 behavior and files remain intact.
