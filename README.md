# Linden

A lightweight customer and lead management application.


A React-based customer and lead management application backed by Supabase.

## Current capabilities

- Customer and lead management screens and dashboard summaries
- A customer details screen that currently shows **hard-coded sample data**, not your database. It is also the page served at `/`; use `/dashboard` for live data
- Supabase email/password authentication
- Authenticated route guards
- Per-user data access enforced by Supabase Row Level Security (RLS)
- Profile roles assigned by trusted database logic, not signup metadata

## Requirements

- Node.js 20 or newer (verified locally with Node 24)
- npm
- A Supabase project

## Local setup

1. Clone the repository and install dependencies:

   ```bash
   npm ci
   ```

2. Create a local environment file:

   ```bash
   cp .env.example .env.local
   ```

3. Set the public Supabase project URL and anon key in `.env.local`:

   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY`

   These values are exposed to the browser bundle. Never put a Supabase service-role key, database password, or provider secret in a `VITE_*` variable.

4. Apply the SQL migrations in `supabase/migrations/` in timestamp order. Existing installations must apply `20261213000000_auth_role_guard.sql` to enforce server-assigned roles and invalidate the seeded demo passwords.

5. Start the development server:

   ```bash
   npm run start
   ```

   The dev server listens on port 4028 on all network interfaces. Without both `VITE_SUPABASE_*` values the app fails at load.

6. Create users through the registration flow or a trusted administrator process. New registrations receive the least-privilege `member` role.

## Build and database security tests

```bash
npm run build
node --test tests/*.test.mjs
npm run serve
```

To run the database migrations and RLS regression suite locally, install Docker and the Supabase CLI, then run:

```bash
supabase start -x studio,mailpit,storage-api,imgproxy,edge-runtime,logflare,vector
supabase test db
```

The database test suite exercises lead ownership, authorized reassignment, role escalation prevention, and cross-user visibility against a local Supabase/Postgres instance. GitHub Actions runs this suite alongside the frontend build.

## Security model

- Authentication is handled by Supabase Auth; the UI does not accept localStorage flags or hard-coded demo credentials as proof of identity.
- CRM routes require an authenticated Supabase session.
- RLS policies scope customer, lead and activity access to the authenticated user.
- Profile role, account activation state and email cannot be changed by an authenticated client.
- New accounts receive the `member` role. Privileged role assignment must be performed by a trusted administrator.
- The Supabase anon key is a public client identifier, not a substitute for RLS. Validate the policies against your own Supabase project before production use.
- Existing installations should review seeded accounts and reset any credentials previously distributed as demo credentials.

## Repository layout

- `src/` — React application
- `src/contexts/AuthContext.jsx` — Supabase session and profile state
- `src/components/ProtectedRoute.jsx` — authenticated route guard
- `src/services/` — CRM data access
- `supabase/migrations/` — database schema, RLS and security migrations

## Status

This is an actively evolving project. GitHub Actions checks the production build and boots a clean local Supabase stack to run the database migrations and pgTAP RLS/security regression suite. Review and apply migrations to a staging project before production deployment.


## Engineering roadmap

See [UPGRADE_ROADMAP.md](UPGRADE_ROADMAP.md) for prioritized gaps, implementation order and release gates.
