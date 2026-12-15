# Design

## Context

The platform Compose stack already has PostgreSQL for the two Order Services and MongoDB with a persistent replica-set volume for Delivery. The PostgreSQL initialization script runs only when the data directory is first initialized and currently creates only the two Order Service databases and roles. Delivery is the only service currently using MongoDB.

## Goals / Non-Goals

**Goals:**
- Give Delivery a dedicated least-privilege PostgreSQL database and credentials.
- Keep the existing MongoDB volume accessible as a temporary migration source.
- Make the normal post-cutover stack independent of MongoDB and document a recoverable operator procedure.

**Non-Goals:**
- Change PostgreSQL schemas or persistence code owned by Delivery Service.
- Automatically delete the MongoDB volume or backup after cutover.
- Change the databases, credentials, or deployment behavior of other services.

## Decisions

- **Use the existing shared PostgreSQL container with a distinct Delivery database and role.** Add separate local environment variables and pass only Delivery's application credentials to the service; do not use the PostgreSQL administrator account or another service's database.
- **Handle both fresh and existing PostgreSQL volumes.** Extend first-initialization provisioning for new volumes and provide a repeatable, idempotent one-shot provisioning procedure for existing volumes, because Docker's PostgreSQL init scripts are not rerun for an already-initialized data directory.
- **Keep MongoDB in a migration-only Compose profile.** Preserve the existing MongoDB service, replica-set initialization, and named volume for the migration source, but exclude them from standard stack startup. Delivery's normal service configuration depends on healthy PostgreSQL, not MongoDB.
- **Provide a one-shot migration Compose service.** Run the Delivery image's migration command with source MongoDB and target PostgreSQL connectivity, depending on both databases being ready. Keep it separate from the long-running Delivery service so the migration can run while Delivery and Courier are stopped.
- **Run the migration in a maintenance window.** Stop Delivery and Courier, back up the existing MongoDB volume, provision the target database, and run the Delivery-owned migration utility with access to both stores. Start the regular stack only after Delivery verifies the migrated records. Leave the source volume and backup intact for recovery; do not automate destructive volume cleanup.
- **Update local setup documentation and secrets examples.** Explain the new Delivery credentials, first-run and existing-volume provisioning, how to activate the migration profile, backup/verification steps, and the standard post-cutover startup. Keep real credentials in the ignored local `.env`, never in Compose or committed scripts.

## Risks / Trade-offs

- [Risk] A developer's PostgreSQL volume already exists, so new init-script entries are skipped → Provide and document an idempotent existing-volume provisioning path.
- [Risk] The source replica-set volume is inaccessible after the Compose update → Reuse the existing volume name in the migration profile and verify the backup/access steps before cutover.
- [Risk] The platform stack starts against an incomplete target → Keep Delivery and Courier stopped until the Delivery migration and verification succeed.
- [Risk] A retained MongoDB volume is mistaken for current authoritative state → Document PostgreSQL as authoritative after cutover and label MongoDB as a recovery source only.

## Migration Plan

1. Build and deploy the Delivery Service PostgreSQL persistence and one-shot migration support.
2. With the new platform branch, provision Delivery's database on either a fresh or existing PostgreSQL volume and start the migration-only MongoDB source.
3. Stop Delivery and Courier, back up MongoDB, run the migration, and verify all Delivery-owned collections.
4. Start the standard Compose stack and verify Delivery readiness and pending work recovery.
5. Retain the MongoDB backup/source until the operator accepts the cutover; remove it only through a separately deliberate cleanup.

