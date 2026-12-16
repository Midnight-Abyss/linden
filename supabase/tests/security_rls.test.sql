BEGIN;

SELECT plan(22);

INSERT INTO auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at,
    raw_user_meta_data, raw_app_meta_data, is_sso_user, is_anonymous
) VALUES
    ('10000000-0000-4000-8000-000000000001', '00000000-0000-0000-0000-000000000000',
     'authenticated', 'authenticated', 'rls-owner@example.test', '', now(), now(), now(),
     '{"full_name":"RLS Owner"}'::jsonb, '{"provider":"email","providers":["email"]}'::jsonb, false, false),
    ('10000000-0000-4000-8000-000000000002', '00000000-0000-0000-0000-000000000000',
     'authenticated', 'authenticated', 'rls-assignee@example.test', '', now(), now(), now(),
     '{"full_name":"RLS Assignee"}'::jsonb, '{"provider":"email","providers":["email"]}'::jsonb, false, false),
    ('10000000-0000-4000-8000-000000000003', '00000000-0000-0000-0000-000000000000',
     'authenticated', 'authenticated', 'rls-outsider@example.test', '', now(), now(), now(),
     '{"full_name":"RLS Outsider"}'::jsonb, '{"provider":"email","providers":["email"]}'::jsonb, false, false),
    ('10000000-0000-4000-8000-000000000004', '00000000-0000-0000-0000-000000000000',
     'authenticated', 'authenticated', 'rls-inactive@example.test', '', now(), now(), now(),
     '{"full_name":"RLS Inactive"}'::jsonb, '{"provider":"email","providers":["email"]}'::jsonb, false, false);

UPDATE public.user_profiles
   SET is_active = false
 WHERE id = '10000000-0000-4000-8000-000000000004';

INSERT INTO public.customers (id, name, created_by)
VALUES (
    '20000000-0000-4000-8000-000000000001',
    'RLS policy fixture',
    '10000000-0000-4000-8000-000000000001'
);

INSERT INTO public.leads (id, customer_id, title, created_by, assigned_to)
VALUES (
    '30000000-0000-4000-8000-000000000001',
    '20000000-0000-4000-8000-000000000001',
    'RLS ownership fixture',
    '10000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002'
);

INSERT INTO public.activities (id, type, title, customer_id, user_id)
VALUES (
    '40000000-0000-4000-8000-000000000001',
    'note',
    'Owner-only activity',
    '20000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000001'
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.role', 'authenticated', true);
SELECT set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000002', true);

SELECT throws_ok(
    $q$INSERT INTO public.leads (id, customer_id, title, created_by, assigned_to)
      VALUES (
        '30000000-0000-4000-8000-000000000002',
        '20000000-0000-4000-8000-000000000001',
        'Inactive assignee insert',
        '10000000-0000-4000-8000-000000000002',
        '10000000-0000-4000-8000-000000000004'
      )$q$,
    'P0001',
    'Lead assignee must be an active user',
    'A lead cannot be created for an inactive assignee'
);

SELECT throws_ok(
    $$UPDATE public.leads
      SET created_by = '10000000-0000-4000-8000-000000000002'
      WHERE id = '30000000-0000-4000-8000-000000000001'$$,
    'P0001',
    'Lead creator cannot be changed',
    'An assignee cannot take ownership of a lead'
);

SELECT throws_ok(
    $$UPDATE public.leads
      SET assigned_to = '10000000-0000-4000-8000-000000000003'
      WHERE id = '30000000-0000-4000-8000-000000000001'$$,
    'P0001',
    'Only the lead creator may reassign a lead',
    'An assignee cannot reassign a lead'
);

SELECT lives_ok(
    $$UPDATE public.leads
      SET status = 'contacted'
      WHERE id = '30000000-0000-4000-8000-000000000001'$$,
    'An assignee may update permitted lead business fields'
);

SELECT is(
    (SELECT created_by::text FROM public.leads
      WHERE id = '30000000-0000-4000-8000-000000000001'),
    '10000000-0000-4000-8000-000000000001',
    'The original creator remains unchanged'
);

SELECT set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);

SELECT throws_ok(
    $q$UPDATE public.leads
      SET assigned_to = '10000000-0000-4000-8000-000000000004'
      WHERE id = '30000000-0000-4000-8000-000000000001'$q$,
    'P0001',
    'Lead assignee must be an active user',
    'A creator cannot reassign a lead to an inactive user'
);

SELECT lives_ok(
    $$UPDATE public.leads
      SET assigned_to = '10000000-0000-4000-8000-000000000003'
      WHERE id = '30000000-0000-4000-8000-000000000001'$$,
    'The original creator may reassign the lead'
);

SELECT is(
    (SELECT assigned_to::text FROM public.leads
      WHERE id = '30000000-0000-4000-8000-000000000001'),
    '10000000-0000-4000-8000-000000000003',
    'The authorized reassignment is persisted'
);

SELECT set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000002', true);

SELECT throws_ok(
    $$UPDATE public.user_profiles SET role = 'admin'
      WHERE id = '10000000-0000-4000-8000-000000000002'$$,
    'P0001',
    'Profile privilege fields can only be changed by a trusted administrator',
    'An authenticated user cannot promote their own profile'
);

SELECT is(
    (SELECT count(*)::integer FROM public.leads
      WHERE id = '30000000-0000-4000-8000-000000000001'),
    0,
    'A former assignee cannot read the lead after reassignment'
);

SELECT set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000003', true);

SELECT is(
    (SELECT count(*)::integer FROM public.customers
      WHERE id = '20000000-0000-4000-8000-000000000001'),
    0,
    'An unrelated authenticated user cannot read another owner customer'
);

SELECT is(
    (SELECT count(*)::integer FROM public.activities
      WHERE id = '40000000-0000-4000-8000-000000000001'),
    0,
    'An unrelated authenticated user cannot read another owner activity'
);

SELECT throws_ok(
    $q$UPDATE public.user_profiles SET is_active = false
      WHERE id = '10000000-0000-4000-8000-000000000003'$q$,
    'P0001',
    'Profile privilege fields can only be changed by a trusted administrator',
    'An authenticated user cannot deactivate their own profile'
);


SELECT set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000004', true);

SELECT is(
    (SELECT count(*)::integer FROM public.user_profiles
      WHERE id = '10000000-0000-4000-8000-000000000004'),
    1,
    'An inactive user can still read their own profile to learn their account state'
);

SELECT is(
    (SELECT count(*)::integer FROM public.customers
      WHERE id = '20000000-0000-4000-8000-000000000001'),
    0,
    'An inactive user cannot read CRM customers'
);

SELECT is(
    (SELECT count(*)::integer FROM public.leads
      WHERE id = '30000000-0000-4000-8000-000000000001'),
    0,
    'An inactive user cannot read CRM leads'
);

SELECT is(
    (SELECT count(*)::integer FROM public.activities
      WHERE id = '40000000-0000-4000-8000-000000000001'),
    0,
    'An inactive user cannot read CRM activities'
);

SELECT throws_ok(
    $q$INSERT INTO public.customers (id, name, created_by)
      VALUES (
        '20000000-0000-4000-8000-000000000002',
        'Inactive user write attempt',
        auth.uid()
      )$q$,
    '42501',
    'new row violates row-level security policy for table "customers"',
    'An inactive user cannot create CRM customers'
);


SELECT ok(
    NOT has_function_privilege('anon', 'public.is_active_authenticated_user()', 'EXECUTE'),
    'Anonymous role cannot execute the active-user authorization helper'
);

SELECT ok(
    has_function_privilege('authenticated', 'public.is_active_authenticated_user()', 'EXECUTE'),
    'Authenticated role can execute the active-user authorization helper'
);

SELECT ok(
    (SELECT proconfig @> ARRAY['search_path=pg_catalog, public, pg_temp']
       FROM pg_proc
      WHERE oid = 'public.is_active_authenticated_user()'::regprocedure),
    'Security-definer authorization helper pins a trusted search path'
);


SELECT is(
    (
        SELECT count(*)::integer
          FROM pg_proc AS p
          JOIN pg_namespace AS n ON n.oid = p.pronamespace
         WHERE n.nspname = 'public'
           AND p.prosecdef
           AND (
               p.proconfig IS NULL
               OR NOT p.proconfig @> ARRAY['search_path=pg_catalog, public, pg_temp']
           )
    ),
    0,
    'Every public SECURITY DEFINER function pins the trusted search path'
);

SELECT * FROM finish();
ROLLBACK;
