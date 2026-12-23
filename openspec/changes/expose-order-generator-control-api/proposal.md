# Proposal

## Why

The order generator is opt-in in Docker Compose but has no host-published control port, so operators cannot change its runtime generation multiplier directly from the host. A loopback-only Compose mapping and clear local instructions make the generator's HTTP control API usable without weakening the demo profile boundary.

## What Changes

- Publish the Order Generator control API on host loopback port 8091 when the `demo` profile is enabled.
- Document how to use the generator control API from the host after the corresponding Order Generator endpoint is available.
- Keep order generation opt-in and preserve the private Compose network.

## Capabilities

### New Capabilities

### Modified Capabilities
- `local-platform-environment`: Extend the order-generation demo requirement to include host-loopback access to the generator control API.

## Impact

- The Order Generator service in `compose.yaml`.
- Platform README instructions and listed host ports.
- Depends on the Order Generator exposing `PUT /control/generation-rate` on container port 8091.
