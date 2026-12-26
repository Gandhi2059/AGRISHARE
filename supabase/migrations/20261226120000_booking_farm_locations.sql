-- =============================================================================
-- KRISHI SATHI - SECURE FARMER FARM LOCATION SHARING
-- Privacy-first 1:1 table linked to bookings. NOT applied remotely yet;
-- review and explicitly approve before pushing to Supabase.
-- =============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS public.booking_locations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE CASCADE,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    province VARCHAR(100),
    district VARCHAR(100),
    municipality VARCHAR(150),
    ward_number INTEGER CHECK (ward_number IS NULL OR (ward_number BETWEEN 1 AND 35)),
    landmark VARCHAR(255),
    latitude NUMERIC(10, 8) NOT NULL CHECK (latitude >= -90 AND latitude <= 90),
    longitude NUMERIC(11, 8) NOT NULL CHECK (longitude >= -180 AND longitude <= 180),
    location_source TEXT NOT NULL DEFAULT 'manual_map' CHECK (
        location_source IN ('gps', 'manual_map')
    ),
    consent_given BOOLEAN NOT NULL CHECK (consent_given = TRUE),
    consent_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    retention_until TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_booking_locations_booking_id
    ON public.booking_locations(booking_id);
CREATE INDEX IF NOT EXISTS idx_booking_locations_owner_id
    ON public.booking_locations(owner_id);
CREATE INDEX IF NOT EXISTS idx_booking_locations_retention
    ON public.booking_locations(retention_until)
    WHERE retention_until IS NOT NULL;

DROP TRIGGER IF EXISTS trg_booking_locations_updated_at ON public.booking_locations;
CREATE TRIGGER trg_booking_locations_updated_at
    BEFORE UPDATE ON public.booking_locations
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- Strict Row Level Security: only the booking's farmer, the booked equipment's
-- owner, or an active admin may read. Only the farmer may insert/update while
-- booking is pending, or delete for privacy revocation.
ALTER TABLE public.booking_locations ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.booking_locations TO authenticated;
GRANT ALL ON public.booking_locations TO service_role;

DROP POLICY IF EXISTS booking_locations_select_authorized ON public.booking_locations;
CREATE POLICY booking_locations_select_authorized
    ON public.booking_locations FOR SELECT
    TO authenticated
    USING (
        farmer_id = auth.uid()
        OR owner_id = auth.uid()
        OR public.is_admin()
    );

DROP POLICY IF EXISTS booking_locations_insert_farmer ON public.booking_locations;
CREATE POLICY booking_locations_insert_farmer
    ON public.booking_locations FOR INSERT
    TO authenticated
    WITH CHECK (
        farmer_id = auth.uid()
        AND consent_given = TRUE
        AND EXISTS (
            SELECT 1
            FROM public.bookings b
            JOIN public.equipment e ON e.id = b.equipment_id
            WHERE b.id = booking_id
              AND b.farmer_id = auth.uid()
              AND e.owner_id = booking_locations.owner_id
              AND b.status = 'pending'
        )
    );

DROP POLICY IF EXISTS booking_locations_update_farmer_pending ON public.booking_locations;
CREATE POLICY booking_locations_update_farmer_pending
    ON public.booking_locations FOR UPDATE
    TO authenticated
    USING (farmer_id = auth.uid())
    WITH CHECK (
        farmer_id = auth.uid()
        AND consent_given = TRUE
        AND EXISTS (
            SELECT 1
            FROM public.bookings b
            WHERE b.id = booking_id
              AND b.farmer_id = auth.uid()
              AND b.status = 'pending'
        )
    );

DROP POLICY IF EXISTS booking_locations_delete_farmer_or_admin ON public.booking_locations;
CREATE POLICY booking_locations_delete_farmer_or_admin
    ON public.booking_locations FOR DELETE
    TO authenticated
    USING (
        farmer_id = auth.uid()
        OR public.is_admin()
    );

-- Retention cleanup helper (invoke via cron/worker after 30 days post-completion).
CREATE OR REPLACE FUNCTION public.purge_expired_booking_locations()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_deleted INTEGER;
BEGIN
    DELETE FROM public.booking_locations bl
    WHERE (bl.retention_until IS NOT NULL AND bl.retention_until <= now())
       OR EXISTS (
           SELECT 1
           FROM public.bookings b
           WHERE b.id = bl.booking_id
             AND b.status IN ('cancelled', 'completed')
             AND b.updated_at <= now() - interval '30 days'
       );
    GET DIAGNOSTICS v_deleted = ROW_COUNT;
    RETURN v_deleted;
END;
$$;

REVOKE ALL ON FUNCTION public.purge_expired_booking_locations() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.purge_expired_booking_locations() TO service_role;

COMMIT;
