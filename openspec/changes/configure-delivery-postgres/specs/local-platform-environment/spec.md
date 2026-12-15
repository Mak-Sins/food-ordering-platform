# Spec Delta

## ADDED Requirements

### Requirement: Delivery uses an isolated PostgreSQL database
The local Compose environment MUST provide Delivery with a dedicated PostgreSQL database and application credentials, separate from the Order Services' databases.

#### Scenario: Delivery starts in the standard stack
- **WHEN** a developer starts the documented standard Compose stack with valid local configuration
- **THEN** Delivery connects to its own PostgreSQL database after PostgreSQL is healthy

#### Scenario: Delivery credentials are configured
- **WHEN** the local stack is configured from the environment example
- **THEN** Delivery's database name, user, and password are configured independently of the Order Services

### Requirement: Legacy MongoDB is available only for the migration cutover
The platform MUST provide a documented, opt-in way to access the existing MongoDB volume during the maintenance-window migration without requiring MongoDB in the steady-state stack.

#### Scenario: Existing MongoDB data is migrated
- **WHEN** an operator follows the migration procedure
- **THEN** the existing MongoDB volume can be backed up and accessed alongside the PostgreSQL target while Delivery and Courier are stopped

#### Scenario: Migration verification does not pass
- **WHEN** the migration procedure detects missing or conflicting target records
- **THEN** the operator is instructed not to cut over and can retain the MongoDB source for recovery

#### Scenario: Standard stack runs after cutover
- **WHEN** the migration is verified and the standard stack is started
- **THEN** Delivery uses PostgreSQL and MongoDB is not required or started
