# Production Readiness Assessment

**Status: NOT TIER 4 QUALIFIED — CRM APPLICATION**  
**Assessment scope:** public repository, default branch `main`.

## What is established
- Supabase row-level security is the authoritative boundary for user-owned customer, lead and activity data; frontend route guards are not treated as authorization.
- SQL migrations assign privileged roles through trusted database logic, preserve creator/assignee invariants, prevent inactive users from reading or mutating CRM records, and keep audit events append-only. All public SECURITY DEFINER functions are being standardized on the explicit `pg_catalog, public, pg_temp` search path by a forward migration, with a catalog-wide pgTAP assertion.
- Local Supabase/PostgreSQL integration tests exercise cross-user visibility, ownership/reassignment, inactive-user restrictions, role escalation and audit-event actor/deletion behavior.
- The database suite contains 33 pgTAP assertions across `security_rls.test.sql` and `audit_events.test.sql`, including active-user helper grants and pinned security-definer search path; CI also builds the frontend and runs session-generation, Supabase configuration and input-guard tests. Exact-head CI run `49740264016` passed frontend build and database-security jobs with all 33 pgTAP assertions, including catalog-wide SECURITY DEFINER search-path verification.
- Exact-head CI run `49644073243` passed frontend and database-security jobs.
- Assessed source revision: `2acf5f5071114031c25ac0ac15c165db74b09e7a`.

## Remaining Tier 4 gates
1. Independently review every table, view, RPC and storage bucket for RLS coverage, privilege escalation and service-role exposure.
2. Validate authentication lifecycle, account deactivation, session revocation, password reset and MFA behavior end to end.
3. Add migration-upgrade rehearsal from representative prior schemas, rollback strategy, backup/restore tests and data-retention controls.
4. Add production observability, audit-event integrity, alerting, incident response and dependency/supply-chain controls.
5. Complete external security review and test tenant isolation under concurrent and adversarial access patterns.
6. Generate and commit a reviewed npm lockfile; CI currently uses `npm install`, so frontend dependency resolution is not fully reproducible.

## Release boundary
Frontend route guards are not an authorization boundary. Database policies and server-side privilege separation must remain authoritative. CI passing does not prove the deployed Supabase project has the same policies, secrets or configuration as the repository.
