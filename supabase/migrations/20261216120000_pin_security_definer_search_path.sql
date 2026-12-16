-- Pin all public SECURITY DEFINER trigger functions to a trusted search path.
-- This is a forward migration: existing deployments must receive the hardened
-- function definitions rather than relying on edits to historical migrations.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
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
SET search_path = pg_catalog, public, pg_temp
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

COMMENT ON FUNCTION public.handle_new_user() IS
    'Creates a least-privilege member profile; signup metadata cannot assign roles.';
COMMENT ON FUNCTION public.prevent_profile_privilege_change() IS
    'Blocks authenticated clients from changing role, is_active, or email fields.';
