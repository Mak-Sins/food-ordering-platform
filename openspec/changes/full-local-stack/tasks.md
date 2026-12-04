# Tasks

## 1. Compose Stack and Run Guide

- [x] 1.1 Add sibling build contexts and runtime configuration for the Router and both Order Services, plus the Order Generator under the opt-in `demo` profile; verify the default and demo Compose configurations contain the intended services, networks, ports, and dependencies.
- [x] 1.2 Update the platform README with prerequisites, `.env` setup, core-stack and demo commands, readiness/log/database checks, and safe cleanup; verify the documented commands and URLs match the Compose configuration.

## 2. Full-Stack Verification

- [ ] 2.1 Build and run the core and demo stacks from the five sibling repositories; verify all application readiness endpoints respond and generated `ONLINE` and `IN_STORE` orders persist only in their respective PostgreSQL databases.
