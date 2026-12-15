# Proposal

## Why

The local Compose stack currently runs MongoDB only for Delivery, while the platform already provides PostgreSQL for other services. Once Delivery state is migrated, the normal stack should provision an isolated PostgreSQL database for Delivery and document the one-time maintenance-window cutover from the existing MongoDB volume.

## What Changes

- Configure Delivery to connect to its own PostgreSQL database and credentials in the local Compose stack.
- Make the standard Compose startup depend on PostgreSQL health rather than MongoDB readiness for Delivery.
- Provide an opt-in migration path that keeps the existing MongoDB volume available as a source during the cutover, then keep MongoDB out of the steady-state stack.
- Update local environment examples and operating documentation with backup, migration, verification, and post-cutover startup steps.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `local-platform-environment`: The local stack must provision and document Delivery's isolated PostgreSQL persistence and its MongoDB-to-PostgreSQL cutover.

## Impact

The platform Compose configuration, PostgreSQL initialization, `.env.example`, and README. This change is coordinated with the Delivery Service persistence migration in its own repository and branch.
