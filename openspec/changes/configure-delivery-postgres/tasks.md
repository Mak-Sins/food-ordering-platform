# Tasks

## 1. Provision Delivery's PostgreSQL Database

- [ ] 1.1 Add dedicated Delivery database/user/password variables to `.env.example` and first-initialization provisioning; verify a fresh PostgreSQL volume creates the isolated database and role.
- [ ] 1.2 Add a repeatable, idempotent provisioning path for existing PostgreSQL volumes; verify rerunning it preserves existing service data and does not expose credentials in committed files.

## 2. Configure Compose Cutover Services

- [ ] 2.1 Configure Delivery with its PostgreSQL JDBC URL and dedicated credentials, and wait for PostgreSQL health; verify the default `docker compose config` has no Delivery dependency on MongoDB.
- [ ] 2.2 Put MongoDB and replica-set initialization in the migration-only profile, preserve the existing Mongo volume name, and add a one-shot Delivery migration service; verify the migration profile resolves both database connections and does not start Delivery or Courier as long-running services.

## 3. Document Migration and Normal Operation

- [ ] 3.1 Update the README with fresh/existing PostgreSQL volume setup, migration-profile commands, maintenance-window stop and backup steps, migration verification, cutover, recovery, and post-cutover startup; verify every documented command matches Compose service/profile names.
- [ ] 3.2 Update normal-stack, MongoDB, and Delivery readiness instructions to identify PostgreSQL as authoritative after cutover and MongoDB as a retained recovery source; verify no obsolete standard-stack MongoDB steps remain.

## 4. Platform Integration Verification

- [ ] 4.1 Validate default and migration-profile Compose configurations and run the documented readiness checks after Delivery's PostgreSQL migration is available; verify other services retain their existing database isolation and startup behavior.
