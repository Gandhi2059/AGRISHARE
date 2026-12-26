-- =============================================================================
-- AGRISHARE - BOOKING EXPIRY, VERIFICATION SYNC & SECURITY HARDENING
-- Target: Applied AFTER 20261220000000_initial_schema.sql
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. Idempotent function to expire stale pending bookings & notify participants
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.expire_stale_pending_bookings()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_expired RECORD;
    v_count INTEGER := 0;
BEGIN
    FOR v_expired IN
        UPDATE public.bookings b
        SET
            status = 'cancelled',
            cancellation_reason = 'Automatically expired after pending window elapsed',
            updated_at = now()
        WHERE b.status = 'pending'
          AND b.expires_at IS NOT NULL
          AND b.expires_at <= now()
        RETURNING b.id, b.equipment_id, b.farmer_id
    LOOP
        v_count := v_count + 1;

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            related_booking_id
        )
        SELECT
            v_expired.farmer_id,
            'Booking Request Expired',
            format(
                'Your pending booking request for %s expired before owner confirmation.',
                COALESCE(e.name, 'equipment')
            ),
            'booking',
            v_expired.id
        FROM public.equipment e
        WHERE e.id = v_expired.equipment_id;

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            related_booking_id
        )
        SELECT
            e.owner_id,
            'Booking Request Expired',
            format(
                'A pending booking request for %s expired without confirmation.',
                COALESCE(e.name, 'equipment')
            ),
            'booking',
            v_expired.id
        FROM public.equipment e
        WHERE e.id = v_expired.equipment_id;
    END LOOP;

    RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.expire_stale_pending_bookings() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.expire_stale_pending_bookings() TO service_role;

-- -----------------------------------------------------------------------------
-- 2. Sync profiles.is_verified when admin approves a user verification record
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sync_profile_verification_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.status = 'approved' AND OLD.status IS DISTINCT FROM 'approved' THEN
        UPDATE public.profiles
        SET is_verified = TRUE, updated_at = now()
        WHERE id = NEW.user_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_verifications_sync_profile ON public.user_verifications;
CREATE TRIGGER trg_user_verifications_sync_profile
    AFTER UPDATE OF status ON public.user_verifications
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_profile_verification_status();

-- -----------------------------------------------------------------------------
-- 3. Helpful index for listing equipment review moderation and audit queries
-- -----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_reviews_created_at ON public.reviews(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_payments_status_created_at ON public.payments(status, created_at DESC);

COMMIT;
