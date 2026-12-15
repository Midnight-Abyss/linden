-- Keep audit triggers compatible with auth.users deletion cascades.
-- During ON DELETE CASCADE, auth.uid() can still identify the deleting actor
-- after the referenced auth.users row is no longer visible. Record the event
-- with a NULL actor rather than violating the audit_events actor foreign key.

CREATE OR REPLACE FUNCTION public.capture_crm_audit_event()
RETURNS TRIGGER
SECURITY DEFINER
LANGUAGE plpgsql
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    affected_id UUID;
    audit_actor UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        affected_id := OLD.id;
    ELSE
        affected_id := NEW.id;
    END IF;

    audit_actor := auth.uid();
    IF audit_actor IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM auth.users WHERE id = audit_actor
    ) THEN
        audit_actor := NULL;
    END IF;

    INSERT INTO public.audit_events (actor_id, entity_type, entity_id, operation)
    VALUES (audit_actor, TG_TABLE_NAME, affected_id, TG_OP);

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.capture_crm_audit_event() FROM PUBLIC;
