# Spec Delta

## MODIFIED Requirements

### Requirement: Order generation is opt-in
The platform Compose configuration MUST start the Order Generator only when the `demo` profile is enabled. Only in that profile, it MUST publish the generator control API on host loopback port 8091 while keeping the service on the private Compose network.

#### Scenario: Developer starts the stack without order generation
- **WHEN** a developer runs `docker compose up --build` without enabling profiles
- **THEN** the application stack starts without the Order Generator producing orders or exposing its host control port

#### Scenario: Developer starts the order-generation demo
- **WHEN** a developer runs `docker compose --profile demo up --build`
- **THEN** the Order Generator starts on the Compose network and publishes orders to the Router

#### Scenario: Developer controls generation from the host
- **GIVEN** the demo profile is running and the Order Generator control API is available
- **WHEN** a developer sends a valid rate-control request to `http://localhost:8091/control/generation-rate`
- **THEN** the request reaches the generator over the host-loopback port mapping
