# Tasks

## 1. Version 2 Schema and Fixtures

- [x] 1.1 Add `contracts/order-v2.schema.json` with the V1 base constraints, V2 `schemaVersion`, fulfillment rules, and bounded delivery address; verify it parses and validates the V2 fixture set.
- [x] 1.2 Add valid and invalid V2 JSON fixtures for online delivery, in-store delivery, in-store pickup, invalid online pickup, missing delivery address, unsupported address values, invalid house numbers, and unsupported schema version; verify all V2 fixtures produce their expected results against the V2 schema.
- [x] 1.3 Run the existing validator against every V1 fixture and the V2 validator against every V2 fixture; verify all V1 behavior remains unchanged and each fixture passes or fails as intended.

## 2. Contract Documentation

- [x] 2.1 Update the platform README to document the V1 and V2 schemas, fulfillment rules, and version-specific validation commands; verify both documented commands run successfully from the repository root.

## 3. DeliveryRequested Event Contract

- [x] 3.1 Add `contracts/delivery-requested-v1.schema.json` and valid/invalid event fixtures for event metadata, bounded delivery addresses, missing fields, and unexpected properties; verify each fixture has its expected result against the event schema.
- [x] 3.2 Document the separate event contract and validation command in the platform README; verify the README validation script passes for V1 orders, V2 orders, and DeliveryRequested events.
