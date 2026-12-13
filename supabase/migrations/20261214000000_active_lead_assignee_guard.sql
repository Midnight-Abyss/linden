-- Prevent assignment of new or reassigned leads to inactive accounts.
-- SECURITY DEFINER is required because user_profiles RLS intentionally hides other users' rows.
CREATE OR REPLACE FUNCTION public.guard_lead_ownership()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    IF NEW.assigned_to IS NOT NULL AND NOT EXISTS (
        SELECT 1
          FROM public.user_profiles AS profile
         WHERE profile.id = NEW.assigned_to
           AND profile.is_active IS TRUE
    ) THEN
        RAISE EXCEPTION 'Lead assignee must be an active user'
            USING ERRCODE = 'P0001';
    END IF;

    IF TG_OP = 'UPDATE' AND auth.role() = 'authenticated' THEN
        IF NEW.created_by IS DISTINCT FROM OLD.created_by THEN
            RAISE EXCEPTION 'Lead creator cannot be changed'
                USING ERRCODE = 'P0001';
        END IF;

        IF auth.uid() IS DISTINCT FROM OLD.created_by
           AND NEW.assigned_to IS DISTINCT FROM OLD.assigned_to THEN
            RAISE EXCEPTION 'Only the lead creator may reassign a lead'
                USING ERRCODE = 'P0001';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS guard_lead_ownership ON public.leads;
CREATE TRIGGER guard_lead_ownership
    BEFORE INSERT OR UPDATE ON public.leads
    FOR EACH ROW
    EXECUTE FUNCTION public.guard_lead_ownership();

REVOKE ALL ON FUNCTION public.guard_lead_ownership() FROM PUBLIC;

COMMENT ON FUNCTION public.guard_lead_ownership() IS
    'Prevents authenticated assignees from changing lead ownership or reassigning leads, and rejects inactive assignees on insert or update.';
