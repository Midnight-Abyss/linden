-- Append-only audit trail for sensitive CRM entity lifecycle changes.
-- Store identifiers and operation metadata only; do not duplicate customer PII.
CREATE TABLE public.audit_events (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    entity_type TEXT NOT NULL CHECK (entity_type IN ('user_profiles', 'customers', 'leads', 'activities')),
    entity_id UUID NOT NULL,
    operation TEXT NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX idx_audit_events_actor_time
    ON public.audit_events (actor_id, occurred_at DESC);
CREATE INDEX idx_audit_events_entity
    ON public.audit_events (entity_type, entity_id, occurred_at DESC);

ALTER TABLE public.audit_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.audit_events FROM anon, authenticated;
GRANT SELECT ON TABLE public.audit_events TO authenticated;

CREATE POLICY audit_events_read_own
    ON public.audit_events
    FOR SELECT
    TO authenticated
    USING (actor_id = auth.uid());

CREATE OR REPLACE FUNCTION public.capture_crm_audit_event()
RETURNS TRIGGER
SECURITY DEFINER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    affected_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        affected_id := OLD.id;
    ELSE
        affected_id := NEW.id;
    END IF;

    INSERT INTO public.audit_events (actor_id, entity_type, entity_id, operation)
    VALUES (auth.uid(), TG_TABLE_NAME, affected_id, TG_OP);

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER audit_user_profiles
    AFTER INSERT OR UPDATE OR DELETE ON public.user_profiles
    FOR EACH ROW EXECUTE FUNCTION public.capture_crm_audit_event();

CREATE TRIGGER audit_customers
    AFTER INSERT OR UPDATE OR DELETE ON public.customers
    FOR EACH ROW EXECUTE FUNCTION public.capture_crm_audit_event();

CREATE TRIGGER audit_leads
    AFTER INSERT OR UPDATE OR DELETE ON public.leads
    FOR EACH ROW EXECUTE FUNCTION public.capture_crm_audit_event();

CREATE TRIGGER audit_activities
    AFTER INSERT OR UPDATE OR DELETE ON public.activities
    FOR EACH ROW EXECUTE FUNCTION public.capture_crm_audit_event();

CREATE OR REPLACE FUNCTION public.prevent_audit_event_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
    -- The actor_id foreign key uses ON DELETE SET NULL so account deletion
    -- can preserve the audit record without retaining a dangling user link.
    -- Permit only that exact referential action; all event content remains
    -- immutable to ordinary updates and deletes.
    IF TG_OP = 'UPDATE'
       AND OLD.actor_id IS NOT NULL
       AND NEW.actor_id IS NULL
       AND NEW.id IS NOT DISTINCT FROM OLD.id
       AND NEW.entity_type IS NOT DISTINCT FROM OLD.entity_type
       AND NEW.entity_id IS NOT DISTINCT FROM OLD.entity_id
       AND NEW.operation IS NOT DISTINCT FROM OLD.operation
       AND NEW.occurred_at IS NOT DISTINCT FROM OLD.occurred_at THEN
        RETURN NEW;
    END IF;

    RAISE EXCEPTION 'audit events are append-only' USING ERRCODE = '42501';
END;
$$;

CREATE TRIGGER audit_events_no_update_delete
    BEFORE UPDATE OR DELETE ON public.audit_events
    FOR EACH ROW EXECUTE FUNCTION public.prevent_audit_event_mutation();

CREATE TRIGGER audit_events_no_truncate
    BEFORE TRUNCATE ON public.audit_events
    FOR EACH STATEMENT EXECUTE FUNCTION public.prevent_audit_event_mutation();
