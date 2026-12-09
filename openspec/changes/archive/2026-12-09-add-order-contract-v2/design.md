# Design

## Context

The platform publishes separate Draft-07 order schemas for V1 and V2. This
change also defines the minimal event contract consumed by the Delivery
Service. See `proposal.md` for motivation and
`specs/shared-order-contract/spec.md` for the contract requirements.

## Goals / Non-Goals

**Goals:**

- Add a versioned V2 contract without changing the meaning or validation of
  V1 orders.
- Define the order/fulfillment relationship and structured delivery-address
  constraints in a machine-readable schema.
- Define the minimal DeliveryRequested event independently of the order
  payload.
- Provide fixtures that make V1, V2, and event compatibility testable.

**Non-Goals:**

- Updating producers or consumers to emit or accept V2 in this change.
- Implementing Order Service outbox publishers or Delivery event consumers.
- Defining RabbitMQ exchange, queue, routing-key, or dead-letter topology.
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

### Define the DeliveryRequested event separately

Add `contracts/delivery-requested-v1.schema.json` as a Draft-07 schema for a
minimal event envelope with exactly `eventVersion`, `eventId`, `eventType`,
`orderId`, `requestedAt`, and `deliveryAddress`. Require `eventVersion` to be
1 and `eventType` to be `DeliveryRequested`; use UUID validation for both IDs,
the existing date-time format support for `requestedAt`, and the same bounded
address values as the V2 order schema. Reject additional event properties so
items and unrelated order data are not copied into the delivery message.

Store valid and invalid event fixtures under
`contracts/fixtures/delivery-requested-v1/`. Include cases for valid delivery
addresses and invalid event metadata, address values, missing fields, and
unexpected envelope fields. This schema describes the message only: order
outbox publication, Delivery consumption, and RabbitMQ topology are separate
implementation work.

### Preserve fixtures and document version-specific validation

Keep the current V1 fixture set in place. Add separate V2 fixtures for online
delivery, in-store delivery, and in-store pickup, plus invalid cases for online
pickup, missing delivery address, unsupported city/street, out-of-range or
non-integer house number, and unsupported schema version. Use clear V2 names
so fixture validators select the matching schema.

Update the platform README to describe both schema files and provide a
version-specific validation command. Document the DeliveryRequested event
schema and its separate fixtures. Validate all V1, V2, and event fixtures
against their matching schemas with the existing Ajv CLI and date-time format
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

1. Add the V2 order schema and DeliveryRequested event schema with separate
   versioned fixtures while leaving V1 order files unchanged.
2. Update the platform README with version-specific validation instructions
   for both order versions and the event.
3. Validate all fixtures against their corresponding schemas and run strict
   OpenSpec validation.
4. In later coordinated changes, update producer and consumer services to
   accept V2 and publish/consume DeliveryRequested events; enable each flow
   only after its required services are ready.

Rollback for this change is removing the V2 and event schemas, their fixtures,
and their README instructions; existing V1 order behavior and files remain
intact.
