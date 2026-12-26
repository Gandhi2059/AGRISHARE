-- =============================================================================
-- AGRISHARE - PAYMENT SECURITY CONSTRAINTS (CONCURRENCY & DUPLICATE PREVENTION)
-- =============================================================================

BEGIN;

-- Ensure at most one active (submitted or completed) payment per booking.
-- Rejected/failed rows are excluded so farmers can resubmit after owner rejection.
CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_one_active_per_booking
    ON public.payments (booking_id)
    WHERE status IN ('submitted', 'completed');

-- Ensure concurrent QR requests cannot create duplicate awaiting_payment rows.
CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_one_awaiting_per_booking
    ON public.payments (booking_id)
    WHERE status = 'awaiting_payment';

COMMIT;
