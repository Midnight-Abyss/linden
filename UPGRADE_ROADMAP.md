# Mini CRM Upgrade Roadmap

## Objective
Make the CRM's identity, tenant isolation and customer lifecycle reliable before expanding collaboration features.

## Priority map (each tier ordered easiest → hardest)

### P0 — Identity and data isolation
1. Keep role assignment server-side and protect profile privilege fields with database triggers/RLS. **Existing migration in place.**
2. Prevent stale profile requests from crossing login/logout sessions. **Done.**
3. Keep service-role credentials server-only and use only public anon credentials in browser configuration.
4. Verify every customer, lead and activity query is tenant-scoped at the database policy layer.
5. Prevent assigned users from changing lead ownership or reassigning leads; permit reassignment only by the original creator. **Migration and RLS regression tests pass in CI.**
6. Repair the original signup trigger migration's malformed PL/pgSQL delimiter so clean database bootstrap is reproducible. **Fixed and verified by the local Supabase CI job.**

### P1 — Verification and auditability
1. Add automated tests for signup, login, logout, refresh and profile-loading races.
2. Add local Supabase integration tests for RLS, role escalation and cross-user CRUD. **Initial pgTAP coverage runs in CI and passes against a clean local Supabase stack.**
3. Add append-only activity/audit events for sensitive profile and customer changes.
4. Add pagination, consistent error contracts and retry-safe mutations.

### P2 — Workflow completeness
1. Add invitation-based team onboarding and trusted admin role management.
2. Add customer/lead import validation and export audit.
3. Add configurable retention, deletion and consent workflows.
4. Add reliable notifications and task/reminder workflows.

### P3 — Scale and integrations
1. Add tenant-aware reporting and team-level access.
2. Add CRM integrations through server-side adapters.
3. Add offline-friendly/mobile workflows with conflict resolution.

## Non-linear implementation workflow
Complete a security slice with both frontend and database tests. If a local Supabase dependency blocks integration testing, continue UI-level and static policy tests without claiming RLS is verified.

## Exit criteria
Cross-user data access is denied by RLS, privilege changes are server-controlled, session transitions are race-safe, and sensitive operations are auditable.


## Implemented hardening — session lifecycle

- Sign-out now advances the session generation before clearing profile state.
- In-flight profile requests from the previous authenticated session are prevented from repopulating state after sign-out.
- Validation gate: production Vite build; this repository currently has no configured automated component-test script.


## Implementation update — 2026-12-13

### Session lifecycle safety
- Invalidate in-flight profile requests on successful sign-out and clear profile-loading state so an old session cannot repopulate profile state.

This slice is committed to `main`. CI and regression-test status are tracked in the implementation batch report; unresolved higher-priority roadmap items remain open.


## Implementation update — 2026-12-13 (session bootstrap ordering)

- An auth-state event now takes precedence over a delayed initial `getSession()` response, preventing stale bootstrap state from overwriting a newer login/logout event.
- Profile refreshes now require both the current session generation and matching authenticated user ID before starting, preventing stale callbacks from loading a prior user's profile after a session transition.
- Successful sign-out invalidates the current user ID as well as the session generation.
- Validation: production build and local Supabase database/RLS CI passed. This repository still lacks a dedicated React component test harness for deterministic auth-event race tests.


## Implementation update — 2026-12-13 (append-only CRM audit events)

- Added database-level audit events for INSERT, UPDATE and DELETE operations on user profiles, customers and leads.
- Audit rows record the authenticated actor, entity type, entity UUID, operation and timestamp; customer/lead PII is not copied into the audit table.
- Authenticated users can read only their own events. Direct INSERT/UPDATE/DELETE access is revoked, and database triggers reject mutation and truncation.
- Added pgTAP coverage for event creation, actor attribution and mutation denial. Apply the migration through the normal Supabase migration workflow before deployment.


## Implementation update — 2026-12-13 (activity audit coverage)

- Extended append-only audit coverage to CRM activities for INSERT, UPDATE, and DELETE operations.
- Audit events continue to store identifiers and operation metadata only; activity titles, descriptions, and other customer content are not copied into the audit table.
- Added a pgTAP assertion that activity creation emits an actor-visible INSERT event.


## Implementation update — 2026-12-13 (audit lifecycle coverage)

- Extended pgTAP coverage to assert that deleting a customer appends a third lifecycle event and records the exact `DELETE` operation.
- The test runs under the authenticated actor context and exercises the existing trigger; no customer PII is copied into the audit record.
- This extends test coverage only. It does not claim to close concurrent authorization races or expand trigger coverage beyond the four existing CRM entity tables.


## Implementation update — 2026-12-13 (audit actor isolation regression)

- Extended pgTAP coverage with a second authenticated user and verified that actor-scoped RLS returns no audit events belonging to another actor.
- The test switches JWT subject identities within the transaction and restores the original actor before the deletion lifecycle assertions.
- This verifies row-level actor isolation in the local database test harness; concurrent authorization-race testing remains separate work.


## Implementation update — 2026-12-13 (stale async profile result isolation)

- Added a pure session-generation guard shared by profile reads and profile updates. An asynchronous result is committed to React state only when both the session generation and user identity still match.
- A delayed sign-out response now clears state only if the session that initiated it is still current; it cannot erase a newer authenticated session event.
- Auth-state callbacks ignore events after provider cleanup.
- Added Node's built-in test-runner coverage for unchanged, stale-generation, changed-user and unauthenticated cases. This is deterministic guard-unit coverage; it is not a two-session database concurrency test.


## Remaining release phases — 2026-12-14

- **P0 — Authorization validation:** add real Supabase integration tests for two simultaneous users, tenant/record ownership, role changes, token expiry and delayed callbacks. Pure session-generation tests do not prove database RLS behavior.
- **P1 — Session lifecycle:** exercise refresh/sign-out races and provider teardown against a local Supabase stack, including network delay and retry conditions.
- **P2 — Auditability:** verify privileged role changes and record access through database-side audit evidence; validate migrations and RLS policies in CI.
- **P3 — Operations:** add backup/restore drills, error telemetry and production deployment controls. These require a disposable Supabase test project or local stack.


## Implementation update — 2026-12-14 (RLS isolation regression expansion)

- Expanded local Supabase pgTAP coverage to prove an unrelated authenticated user cannot read another user's customer or activity records.
- Added a direct regression proving authenticated users cannot deactivate their own profile through the client role. The suite still validates lead reassignment/ownership and self-promotion rejection.
- These are database-level single-transaction RLS/trigger tests. Multi-connection race testing, privileged admin audit attribution and production backup/restore drills remain separate operational gates.


## Cloud experimentation plan — 2026-12-14

A project-specific alternatives matrix and prioritized, non-linear implementation path is maintained in [docs/EXPERIMENTAL_ALTERNATIVES.md](docs/EXPERIMENTAL_ALTERNATIVES.md). The plan separates low-risk local contract work, opt-in cloud prototypes, and production-only validation. No paid AWS resources or external provider accounts were provisioned as part of this planning commit. Local/offline behavior remains the baseline; provider migrations require parity tests and explicit operational approval.


## Cloud experiment implementation — 2026-12-14

- Added a browser-safe Supabase configuration validator: HTTPS is required outside local development, URL credentials/query fragments are rejected, and only a publishable key or JWT with role=anon is accepted. Secret/service-role keys are rejected before client initialization.
- Added CI tests for these boundaries. This hardens the existing Supabase deployment path and creates a useful baseline for comparing Cognito/Amplify without exposing privileged credentials.


## Implementation update — 2026-12-14 (active lead assignee enforcement)

- Added a database trigger that rejects lead creation or reassignment when the target profile is inactive.
- The trigger uses a narrowly scoped SECURITY DEFINER function with a fixed search path because user_profiles intentionally exposes only the current user's row under RLS; the active-state check must not be bypassed by RLS visibility.
- Existing creator-only reassignment and immutable creator checks remain enforced on UPDATE.
- Added pgTAP coverage for inactive assignee rejection on both INSERT and UPDATE.
- Validation: clean local Supabase migration and database-security tests passed; frontend build and session/config regression tests also passed on commit e9197a9e.


## CI reproducibility note — 2026-12-14

- The repository does not currently contain a committed npm lockfile. CI therefore retains `npm install`; `npm ci` is not valid until a lockfile is generated, reviewed and committed. This remains a reproducibility gap rather than silently generating a lockfile during CI.


## Implementation update — 2026-12-15 (Supabase project-origin validation)

- Browser Supabase configuration now rejects URL path suffixes and accepts only the project origin (root path), preventing accidental use of a REST/Auth endpoint path as the SDK base URL.
- Added regression coverage for a URL containing `/rest/v1`.
- Existing HTTPS, local-development, credential, query/fragment and public-key checks remain in force. This does not replace database RLS or provisioned multi-tenant integration testing.


## Implementation update — 2026-12-15 (bounded CRM batch inputs)

- Added a shared UUID batch validator that rejects non-array, empty, malformed and oversized selections, and normalizes/deduplicates UUIDs before constructing PostgREST filters.
- Bulk lead status updates now cap selection at 100 records and accept only the database-defined lead status enum values.
- Customer bulk deletion caps selections at 100 records; explicit customer exports cap selections at 500 records. An omitted export selection retains the existing full-export behavior.
- Added Node regression tests and wired them into frontend CI.
- This is client-side input/resource hardening only. PostgreSQL RLS and constraints remain the authorization boundary; these checks do not replace server-side limits or pagination.

## Implementation update — 2026-12-15 (UUID batch ceiling validation)

- Validated the configurable UUID batch ceiling as a safe integer between 1 and 1,000 before iterating caller-supplied values.
- Prevents invalid values such as booleans, fractions, NaN, infinity, zero, and unbounded caller-selected ceilings from weakening the batch-size contract.
- Added regression tests for invalid ceilings while preserving the existing 500-item configured export case.


## Validation update — 2026-12-15 (UUID batch resource boundaries)

- Added boundary coverage for a batch exactly at the configured 1,000-item ceiling and for a batch one item over the ceiling.
- The exact-limit test uses duplicate UUIDs to prove the resource ceiling is enforced before deduplication, so duplicates cannot be used to bypass the input-work bound.
- Added a sparse-array regression to ensure holes are rejected as invalid identifiers rather than skipped.


## Implementation update — 2026-12-15 (bounded activity queries)

- Added strict safe-integer validation for activity query limits (1–500) and summary windows (1–3,650 days) before authentication/network work.
- Rejects negative, fractional, non-finite, boolean, and oversized caller-controlled values instead of forwarding them to PostgREST or date arithmetic.
- Added Node regression coverage for lower/upper boundaries and malformed values.
- This is a client-side request bound; database-side pagination, RLS and server-enforced resource quotas remain required.


## Security update — 2026-12-15 (audit retention on account deletion)

- Fixed a referential-action conflict in the append-only audit table: deleting an auth user invokes the `actor_id ON DELETE SET NULL` foreign-key update, which the previous immutability trigger rejected.
- The trigger now permits only the exact actor-reference nullification when every other audit-event field is unchanged. Direct updates, deletes and truncation remain rejected.
- Added a database regression that deletes an actor after customer lifecycle events and verifies the three historical records remain while their actor references become null.
- This preserves audit history without retaining a dangling auth-user reference. Privileged database administrators remain outside the protection boundary of application-level append-only triggers.


## Security update — 2026-12-15 (audit events during auth-user cascades)

- Account deletion cascades to `user_profiles`; its audit trigger previously attempted to write the deleting user's JWT subject into `audit_events.actor_id` after the referenced `auth.users` row was no longer visible, violating the foreign key.
- The audit trigger now checks whether the JWT actor still exists and records a NULL actor for cascade events after account removal. Existing audit records are retained, with their actor references nulled by the FK action.
- Added an integration assertion that both customer history and the cascaded profile-deletion event remain valid after auth-user deletion.
