# Tasks

## 1. Publish the generator control port

- [x] 1.1 After the Order Generator control API is implemented on container port 8091, add a `127.0.0.1:8091:8091` mapping under its existing `demo` profile; verify `docker compose --profile demo config` shows the loopback binding and the service remains profile-gated.

## 2. Document host controls

- [x] 2.1 Update the platform README host-port list and demo instructions with the `PUT /control/generation-rate` request examples for 1x, 5x, 10x, and 50x; verify each example uses the documented port and JSON multiplier.
