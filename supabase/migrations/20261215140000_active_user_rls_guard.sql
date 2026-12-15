-- Enforce account deactivation at the database authorization boundary.
-- A valid Supabase JWT is not sufficient when the associated CRM profile is inactive.

CREATE OR REPLACE FUNCTION public.is_active_authenticated_user()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
          FROM public.user_profiles AS profile
         WHERE profile.id = auth.uid()
           AND profile.is_active IS TRUE
    );
$$;

REVOKE ALL ON FUNCTION public.is_active_authenticated_user() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_active_authenticated_user() TO authenticated;

-- Keep profile reads available so the client can discover that the account is disabled,
-- but do not allow disabled users to mutate their profile or CRM records.
DROP POLICY IF EXISTS "users_update_own_profile" ON public.user_profiles;
CREATE POLICY "users_update_own_profile"
    ON public.user_profiles
    FOR UPDATE
    TO authenticated
    USING (id = auth.uid() AND public.is_active_authenticated_user())
    WITH CHECK (id = auth.uid() AND public.is_active_authenticated_user());

DROP POLICY IF EXISTS "users_manage_own_customers" ON public.customers;
CREATE POLICY "users_manage_own_customers"
    ON public.customers
    FOR ALL
    TO authenticated
    USING (created_by = auth.uid() AND public.is_active_authenticated_user())
    WITH CHECK (created_by = auth.uid() AND public.is_active_authenticated_user());

DROP POLICY IF EXISTS "users_read_visible_leads" ON public.leads;
DROP POLICY IF EXISTS "users_create_own_leads" ON public.leads;
DROP POLICY IF EXISTS "users_update_visible_leads" ON public.leads;
DROP POLICY IF EXISTS "users_delete_own_leads" ON public.leads;

CREATE POLICY "users_read_visible_leads"
    ON public.leads
    FOR SELECT
    TO authenticated
    USING (
        (created_by = auth.uid() OR assigned_to = auth.uid())
        AND public.is_active_authenticated_user()
    );

CREATE POLICY "users_create_own_leads"
    ON public.leads
    FOR INSERT
    TO authenticated
    WITH CHECK (created_by = auth.uid() AND public.is_active_authenticated_user());

CREATE POLICY "users_update_visible_leads"
    ON public.leads
    FOR UPDATE
    TO authenticated
    USING (
        (created_by = auth.uid() OR assigned_to = auth.uid())
        AND public.is_active_authenticated_user()
    )
    WITH CHECK (
        (created_by = auth.uid() OR assigned_to = auth.uid())
        AND public.is_active_authenticated_user()
    );

CREATE POLICY "users_delete_own_leads"
    ON public.leads
    FOR DELETE
    TO authenticated
    USING (created_by = auth.uid() AND public.is_active_authenticated_user());

DROP POLICY IF EXISTS "users_manage_own_activities" ON public.activities;
CREATE POLICY "users_manage_own_activities"
    ON public.activities
    FOR ALL
    TO authenticated
    USING (user_id = auth.uid() AND public.is_active_authenticated_user())
    WITH CHECK (user_id = auth.uid() AND public.is_active_authenticated_user());

COMMENT ON FUNCTION public.is_active_authenticated_user() IS
    'Returns true only for an authenticated subject with an active CRM profile; used by RLS policies to enforce account deactivation.';
