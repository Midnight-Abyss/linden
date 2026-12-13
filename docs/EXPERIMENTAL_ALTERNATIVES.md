# Cloud experiment map

## P0 — Auth and authorization parity
- Easy: document Supabase schema, RLS assumptions and auth claims.
- Easy: provider-neutral tenant-boundary tests.
- Medium: compare Supabase Auth/Postgres with Cognito + Aurora PostgreSQL in disposable staging.
- Hard: prove RLS-equivalent authorization and session revocation across migrations.

## P1 — Hosting and event work
- Easy: build static frontend artifact.
- Medium: compare Amplify Gen 3 with Cloudflare Pages/Workers; keep secrets server-side.
- Hard: SQS/Lambda or Cloudflare Queues only for genuine async workflows.

## P2 — Alternatives
Supabase vs Cognito + Aurora; Amplify vs Cloudflare Pages/Workers vs Vercel; CloudWatch/X-Ray vs OpenTelemetry/Grafana.

## Non-absolute path
Authorization contract tests first; hosting can be tested independently. No auth/database migration until tenant-isolation tests pass against both.

## Acceptance
RLS parity, no client service-role key, secure tokens/cookies, migration rollback, no production customer data in experiments.