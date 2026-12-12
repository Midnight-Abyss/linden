-- Preserve lead ownership and restrict reassignment to the original creator.
-- Assigned users may update lead business fields, but cannot claim or transfer ownership.

CREATE OR REPLACE FUNCTION public.guard_lead_ownership()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    IF auth.role() = 'authenticated' THEN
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
    BEFORE UPDATE ON public.leads
    FOR EACH ROW
    EXECUTE FUNCTION public.guard_lead_ownership();

DROP POLICY IF EXISTS "users_manage_own_leads" ON public.leads;

CREATE POLICY "users_read_visible_leads"
    ON public.leads
    FOR SELECT
    TO authenticated
    USING (created_by = auth.uid() OR assigned_to = auth.uid());

CREATE POLICY "users_create_own_leads"
    ON public.leads
    FOR INSERT
    TO authenticated
    WITH CHECK (created_by = auth.uid());

CREATE POLICY "users_update_visible_leads"
    ON public.leads
    FOR UPDATE
    TO authenticated
    USING (created_by = auth.uid() OR assigned_to = auth.uid())
    WITH CHECK (created_by = auth.uid() OR assigned_to = auth.uid());

CREATE POLICY "users_delete_own_leads"
    ON public.leads
    FOR DELETE
    TO authenticated
    USING (created_by = auth.uid());

COMMENT ON FUNCTION public.guard_lead_ownership() IS
    'Prevents authenticated assignees from changing lead ownership or reassigning leads.';
