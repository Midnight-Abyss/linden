BEGIN;

SELECT plan(11);

INSERT INTO auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at,
    raw_user_meta_data, raw_app_meta_data, is_sso_user, is_anonymous
) VALUES (
    '11000000-0000-4000-8000-000000000001',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'audit-owner@example.test', '',
    now(), now(), now(),
    '{"full_name":"Audit Owner"}'::jsonb,
    '{"provider":"email","providers":["email"]}'::jsonb,
    false, false
);

INSERT INTO auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at,
    raw_user_meta_data, raw_app_meta_data, is_sso_user, is_anonymous
) VALUES (
    '11000000-0000-4000-8000-000000000002',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'audit-observer@example.test', '',
    now(), now(), now(),
    '{"full_name":"Audit Observer"}'::jsonb,
    '{"provider":"email","providers":["email"]}'::jsonb,
    false, false
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.role', 'authenticated', true);
SELECT set_config('request.jwt.claim.sub', '11000000-0000-4000-8000-000000000001', true);

INSERT INTO public.customers (id, name, created_by)
VALUES (
    '21000000-0000-4000-8000-000000000001',
    'Audit fixture',
    auth.uid()
);

UPDATE public.customers
SET notes = 'Updated fixture'
WHERE id = '21000000-0000-4000-8000-000000000001';

INSERT INTO public.activities (id, type, title, customer_id, user_id)
VALUES (
    '31000000-0000-4000-8000-000000000001',
    'note',
    'Audit fixture activity',
    '21000000-0000-4000-8000-000000000001',
    auth.uid()
);

SELECT is(
    (SELECT count(*)::integer FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'),
    2,
    'Customer insert and update produce audit events visible to the actor'
);

SELECT is(
    (SELECT operation FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'
      ORDER BY id ASC LIMIT 1),
    'INSERT',
    'The audit event records the original operation'
);

SELECT is(
    (SELECT actor_id::text FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'
      ORDER BY id ASC LIMIT 1),
    auth.uid()::text,
    'The audit event records the authenticated actor'
);

SELECT throws_ok(
    $$UPDATE public.audit_events SET operation = 'DELETE'
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'$$,
    '42501',
    'permission denied for table audit_events',
    'Audit events cannot be updated by authenticated users'
);

SELECT is(
    (SELECT count(*)::integer FROM public.audit_events
      WHERE entity_type = 'activities'
        AND entity_id = '31000000-0000-4000-8000-000000000001'
        AND operation = 'INSERT'),
    1,
    'Activity creation produces an actor-visible audit event'
);

SELECT throws_ok(
    $$DELETE FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'$$,
    '42501',
    'permission denied for table audit_events',
    'Audit events cannot be deleted by authenticated users'
);

SELECT set_config('request.jwt.claim.sub', '11000000-0000-4000-8000-000000000002', true);
SELECT is(
    (SELECT count(*)::integer FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'),
    0,
    'A different authenticated user cannot read another actor audit events'
);
SELECT set_config('request.jwt.claim.sub', '11000000-0000-4000-8000-000000000001', true);

DELETE FROM public.customers
WHERE id = '21000000-0000-4000-8000-000000000001';

SELECT is(
    (SELECT count(*)::integer FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'),
    3,
    'Customer deletion appends a third lifecycle event'
);

SELECT is(
    (SELECT operation FROM public.audit_events
      WHERE entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'
      ORDER BY id DESC LIMIT 1),
    'DELETE',
    'The final lifecycle event records DELETE'
);

-- Removing an account must preserve its audit history while the FK nulls
-- actor_id. This exercises the exact update issued by ON DELETE SET NULL.
RESET ROLE;
DELETE FROM auth.users
 WHERE id = '11000000-0000-4000-8000-000000000001';

SELECT is(
    (SELECT count(*)::integer FROM public.audit_events
      WHERE actor_id IS NULL
        AND entity_type = 'customers'
        AND entity_id = '21000000-0000-4000-8000-000000000001'),
    3,
    'Deleting the actor preserves prior events and nulls only actor_id'
);

SELECT is(
    (SELECT count(*)::integer FROM public.audit_events
      WHERE actor_id IS NULL
        AND entity_type = 'user_profiles'
        AND operation = 'DELETE'),
    1,
    'Cascaded profile deletion records an event without a dangling actor reference'
);

SELECT * FROM finish();
ROLLBACK;
