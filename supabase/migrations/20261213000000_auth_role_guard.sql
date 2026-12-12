-- Prevent authenticated users from promoting themselves or changing account status.
-- Apply to existing installations as well as fresh databases.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    INSERT INTO public.user_profiles (id, email, full_name, role)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
        'member'::public.user_role
    );
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.prevent_profile_privilege_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF auth.role() = 'authenticated' AND (
        NEW.role IS DISTINCT FROM OLD.role OR
        NEW.is_active IS DISTINCT FROM OLD.is_active OR
        NEW.email IS DISTINCT FROM OLD.email
    ) THEN
        RAISE EXCEPTION 'Profile privilege fields can only be changed by a trusted administrator';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS prevent_profile_privilege_change ON public.user_profiles;
CREATE TRIGGER prevent_profile_privilege_change
    BEFORE UPDATE ON public.user_profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_profile_privilege_change();

DROP POLICY IF EXISTS "users_manage_own_user_profiles" ON public.user_profiles;
DROP POLICY IF EXISTS "users_read_own_profile" ON public.user_profiles;
DROP POLICY IF EXISTS "users_update_own_profile" ON public.user_profiles;

CREATE POLICY "users_read_own_profile"
    ON public.user_profiles
    FOR SELECT
    TO authenticated
    USING (id = auth.uid());

CREATE POLICY "users_update_own_profile"
    ON public.user_profiles
    FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

COMMENT ON FUNCTION public.handle_new_user() IS
    'Creates a least-privilege member profile; signup metadata cannot assign roles.';
COMMENT ON FUNCTION public.prevent_profile_privilege_change() IS
    'Blocks authenticated clients from changing role, is_active, or email fields.';

-- Invalidate the known sample passwords from the original seed migration.
-- Accounts are retained; each must be reset through the trusted admin process.
DO $$
DECLARE
    demo_user_ids uuid[];
BEGIN
    SELECT array_agg(id)
      INTO demo_user_ids
      FROM auth.users
     WHERE email IN ('admin@company.com', 'manager@company.com', 'sales@company.com');

    UPDATE auth.users
       SET encrypted_password = crypt(gen_random_uuid()::text, gen_salt('bf', 12)),
           updated_at = now()
     WHERE email IN ('admin@company.com', 'manager@company.com', 'sales@company.com');

    IF demo_user_ids IS NOT NULL AND to_regclass('auth.sessions') IS NOT NULL THEN
        DELETE FROM auth.sessions WHERE user_id = ANY(demo_user_ids);
    END IF;
END;
$$;
