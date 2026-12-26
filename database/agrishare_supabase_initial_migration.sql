-- =============================================================================
-- AGRISHARE (AGRICULTURE EQUIPMENT SHARING) - SUPABASE POSTGRESQL MIGRATION
-- Architecture: Hybrid (Flutter + Supabase + Node.js/Express)
-- Target: Fresh Supabase PostgreSQL Database
-- =============================================================================

BEGIN;

-- =============================================================================
-- 1. EXTENSIONS
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- =============================================================================
-- 2. UTILITY & AUTHORIZATION HELPER FUNCTIONS
-- =============================================================================

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

-- =============================================================================
-- 3. CORE & SUPPORTING TABLES (12 PRINCIPAL TABLES)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 3.1 PROFILES (1:1 with auth.users)
-- -----------------------------------------------------------------------------
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL CHECK (char_length(btrim(name)) BETWEEN 2 AND 100),
    email VARCHAR(254) NOT NULL UNIQUE,
    phone VARCHAR(20) UNIQUE CHECK (
        phone IS NULL OR phone ~ '^9[678][0-9]{8}$'
    ),
    role TEXT NOT NULL DEFAULT 'farmer' CHECK (role IN ('farmer', 'owner', 'admin')),
    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'pending')),
    profile_image TEXT,
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_profiles_role_status ON public.profiles(role, status);

-- Security-definer helpers avoid recursive RLS checks on public.profiles.
-- Placed after public.profiles exists so PostgreSQL validates LANGUAGE sql bodies.
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
          AND role = 'admin'
          AND status = 'active'
    );
$$;

CREATE OR REPLACE FUNCTION public.is_active_owner()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
          AND role IN ('owner', 'admin')
          AND status = 'active'
    );
$$;

-- -----------------------------------------------------------------------------
-- 3.2 EQUIPMENT
-- -----------------------------------------------------------------------------
CREATE TABLE public.equipment (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL CHECK (char_length(btrim(name)) > 0),
    type VARCHAR(100) NOT NULL CHECK (char_length(btrim(type)) > 0),
    brand VARCHAR(100),
    model VARCHAR(100),
    number_plate VARCHAR(50),
    manufacturing_year INTEGER CHECK (
        manufacturing_year IS NULL
        OR (manufacturing_year >= 1900 AND manufacturing_year <= EXTRACT(YEAR FROM now())::INTEGER + 1)
    ),
    purchase_year INTEGER CHECK (
        purchase_year IS NULL
        OR (purchase_year >= 1900 AND purchase_year <= EXTRACT(YEAR FROM now())::INTEGER + 1)
    ),
    equipment_condition VARCHAR(50),
    usage_duration VARCHAR(100),
    purpose TEXT,
    description TEXT,
    rental_type TEXT NOT NULL DEFAULT 'both' CHECK (rental_type IN ('hourly', 'daily', 'both')),
    price_per_hour NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (price_per_hour >= 0),
    price_per_day NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (price_per_day >= 0),
    location VARCHAR(255),
    province VARCHAR(100),
    district VARCHAR(100),
    municipality VARCHAR(150),
    latitude NUMERIC(10, 8) CHECK (latitude IS NULL OR (latitude >= -90 AND latitude <= 90)),
    longitude NUMERIC(11, 8) CHECK (longitude IS NULL OR (longitude >= -180 AND longitude <= 180)),
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    listing_status TEXT NOT NULL DEFAULT 'pending' CHECK (listing_status IN ('pending', 'approved', 'rejected')),
    approved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    rejection_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT equipment_years_order_chk CHECK (
        manufacturing_year IS NULL
        OR purchase_year IS NULL
        OR purchase_year >= manufacturing_year
    ),
    CONSTRAINT equipment_rental_pricing_chk CHECK (
        (rental_type = 'hourly' AND price_per_hour > 0)
        OR (rental_type = 'daily' AND price_per_day > 0)
        OR (rental_type = 'both' AND price_per_hour > 0 AND price_per_day > 0)
    )
);

CREATE INDEX idx_equipment_owner_id ON public.equipment(owner_id);
CREATE INDEX idx_equipment_discovery ON public.equipment(listing_status, is_available, type);
CREATE INDEX idx_equipment_location_admin ON public.equipment(province, district, municipality);
CREATE INDEX idx_equipment_coords ON public.equipment(latitude, longitude) WHERE latitude IS NOT NULL AND longitude IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 3.3 EQUIPMENT IMAGES
-- -----------------------------------------------------------------------------
CREATE TABLE public.equipment_images (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    equipment_id UUID NOT NULL REFERENCES public.equipment(id) ON DELETE CASCADE,
    storage_path TEXT NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    display_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_equipment_images_equipment_id ON public.equipment_images(equipment_id);
CREATE UNIQUE INDEX idx_equipment_images_one_primary
    ON public.equipment_images(equipment_id)
    WHERE is_primary = TRUE;

-- -----------------------------------------------------------------------------
-- 3.4 EQUIPMENT AVAILABILITY (Owner-managed blackout / custom windows)
-- -----------------------------------------------------------------------------
CREATE TABLE public.equipment_availability (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    equipment_id UUID NOT NULL REFERENCES public.equipment(id) ON DELETE CASCADE,
    start_at TIMESTAMPTZ NOT NULL,
    end_at TIMESTAMPTZ NOT NULL,
    is_available BOOLEAN NOT NULL DEFAULT FALSE,
    reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT equipment_availability_interval_chk CHECK (end_at > start_at)
);

CREATE INDEX idx_equipment_availability_equipment_id ON public.equipment_availability(equipment_id, start_at, end_at);

-- -----------------------------------------------------------------------------
-- 3.5 BOOKINGS (With PostgreSQL GIST overlap exclusion)
-- -----------------------------------------------------------------------------
CREATE TABLE public.bookings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    equipment_id UUID NOT NULL REFERENCES public.equipment(id) ON DELETE CASCADE,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    start_at TIMESTAMPTZ NOT NULL,
    end_at TIMESTAMPTZ NOT NULL,
    rental_type TEXT NOT NULL CHECK (rental_type IN ('hourly', 'daily')),
    unit_price NUMERIC(10, 2) NOT NULL CHECK (unit_price > 0),
    total_price NUMERIC(12, 2) NOT NULL CHECK (total_price > 0),
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'cancelled', 'completed')),
    payment_status TEXT NOT NULL DEFAULT 'unpaid' CHECK (payment_status IN ('unpaid', 'pending', 'paid', 'failed', 'refunded')),
    cancellation_reason TEXT,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT bookings_interval_chk CHECK (end_at > start_at),
    CONSTRAINT bookings_no_overlap EXCLUDE USING gist (
        equipment_id WITH =,
        tstzrange(start_at, end_at, '[)') WITH &&
    ) WHERE (status IN ('pending', 'confirmed'))
);

CREATE INDEX idx_bookings_equipment_id ON public.bookings(equipment_id, status);
CREATE INDEX idx_bookings_farmer_id ON public.bookings(farmer_id, created_at DESC);
CREATE INDEX idx_bookings_expires_at ON public.bookings(expires_at) WHERE status = 'pending';

-- -----------------------------------------------------------------------------
-- 3.6 OWNER PAYMENT ACCOUNTS (Direct P2P Owner Payout Details, 0% Commission)
-- -----------------------------------------------------------------------------
CREATE TABLE public.owner_payment_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
    preferred_method TEXT NOT NULL DEFAULT 'esewa' CHECK (
        preferred_method IN ('khalti', 'esewa', 'bank', 'fonepay')
    ),
    account_holder_name VARCHAR(120) NOT NULL CHECK (char_length(btrim(account_holder_name)) >= 2),
    khalti_id VARCHAR(60),
    esewa_id VARCHAR(60),
    bank_name VARCHAR(120),
    bank_account_number VARCHAR(60),
    bank_branch VARCHAR(120),
    fonepay_id VARCHAR(80),
    payment_instructions TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT owner_payment_method_details_chk CHECK (
        (preferred_method = 'khalti' AND khalti_id IS NOT NULL AND char_length(btrim(khalti_id)) > 0)
        OR (preferred_method = 'esewa' AND esewa_id IS NOT NULL AND char_length(btrim(esewa_id)) > 0)
        OR (preferred_method = 'fonepay' AND fonepay_id IS NOT NULL AND char_length(btrim(fonepay_id)) > 0)
        OR (
            preferred_method = 'bank'
            AND bank_name IS NOT NULL AND char_length(btrim(bank_name)) > 0
            AND bank_account_number IS NOT NULL AND char_length(btrim(bank_account_number)) > 0
        )
    )
);

CREATE INDEX idx_owner_payment_accounts_owner_id ON public.owner_payment_accounts(owner_id);

-- -----------------------------------------------------------------------------
-- 3.7 PAYMENTS (Direct Owner QR Payments, 0% Platform Commission)
-- -----------------------------------------------------------------------------
CREATE TABLE public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL REFERENCES public.bookings(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    owner_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    provider TEXT NOT NULL DEFAULT 'owner_qr' CHECK (
        provider IN ('owner_qr', 'khalti', 'esewa', 'bank', 'fonepay', 'cash')
    ),
    pidx VARCHAR(150) UNIQUE,
    transaction_id VARCHAR(150) UNIQUE,
    farmer_reference VARCHAR(150),
    qr_payload TEXT,
    amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
    commission_amount NUMERIC(12, 2) NOT NULL DEFAULT 0 CHECK (commission_amount = 0),
    recipient_amount NUMERIC(12, 2) NOT NULL CHECK (recipient_amount > 0),
    status TEXT NOT NULL DEFAULT 'awaiting_payment' CHECK (
        status IN (
            'awaiting_payment',
            'submitted',
            'initiated',
            'pending',
            'completed',
            'rejected',
            'failed',
            'refunded'
        )
    ),
    rejection_reason TEXT,
    confirmed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    raw_payload JSONB,
    verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_payments_booking_id ON public.payments(booking_id);
CREATE INDEX idx_payments_user_id ON public.payments(user_id, created_at DESC);
CREATE INDEX idx_payments_owner_id ON public.payments(owner_id, status, created_at DESC);
CREATE UNIQUE INDEX idx_payments_one_active_per_booking
    ON public.payments(booking_id)
    WHERE status IN ('submitted', 'completed');
CREATE UNIQUE INDEX idx_payments_one_awaiting_per_booking
    ON public.payments(booking_id)
    WHERE status = 'awaiting_payment';

-- -----------------------------------------------------------------------------
-- 3.7 REVIEWS (Linked to completed bookings, one review per booking)
-- -----------------------------------------------------------------------------
CREATE TABLE public.reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL UNIQUE REFERENCES public.bookings(id) ON DELETE CASCADE,
    equipment_id UUID NOT NULL REFERENCES public.equipment(id) ON DELETE CASCADE,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_reviews_equipment_id ON public.reviews(equipment_id, created_at DESC);
CREATE INDEX idx_reviews_farmer_id ON public.reviews(farmer_id);

-- -----------------------------------------------------------------------------
-- 3.8 NOTIFICATIONS
-- -----------------------------------------------------------------------------
CREATE TABLE public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    type VARCHAR(50) NOT NULL DEFAULT 'general',
    related_booking_id UUID REFERENCES public.bookings(id) ON DELETE SET NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_notifications_user_unread ON public.notifications(user_id, is_read, created_at DESC);

-- -----------------------------------------------------------------------------
-- 3.9 COMPLAINTS
-- -----------------------------------------------------------------------------
CREATE TABLE public.complaints (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID REFERENCES public.bookings(id) ON DELETE SET NULL,
    equipment_id UUID REFERENCES public.equipment(id) ON DELETE SET NULL,
    reporter_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    reported_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    subject VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_review', 'resolved', 'dismissed')),
    resolution_notes TEXT,
    resolved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_complaints_reporter_id ON public.complaints(reporter_id, created_at DESC);
CREATE INDEX idx_complaints_status ON public.complaints(status, created_at DESC);

-- -----------------------------------------------------------------------------
-- 3.10 USER VERIFICATIONS
-- -----------------------------------------------------------------------------
CREATE TABLE public.user_verifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    document_type VARCHAR(100) NOT NULL,
    document_path TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    reviewer_notes TEXT,
    reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_user_verifications_user_id ON public.user_verifications(user_id, status);

-- -----------------------------------------------------------------------------
-- 3.11 MAINTENANCE RECORDS
-- -----------------------------------------------------------------------------
CREATE TABLE public.maintenance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    equipment_id UUID NOT NULL REFERENCES public.equipment(id) ON DELETE CASCADE,
    owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    description TEXT NOT NULL,
    cost NUMERIC(10, 2) CHECK (cost IS NULL OR cost >= 0),
    maintenance_date DATE NOT NULL,
    next_service_date DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_maintenance_records_equipment_id ON public.maintenance_records(equipment_id, maintenance_date DESC);

-- -----------------------------------------------------------------------------
-- 3.12 AUDIT LOGS
-- -----------------------------------------------------------------------------
CREATE TABLE public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    action VARCHAR(120) NOT NULL,
    entity_type VARCHAR(80) NOT NULL,
    entity_id UUID,
    metadata JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_audit_logs_entity ON public.audit_logs(entity_type, entity_id, created_at DESC);
CREATE INDEX idx_audit_logs_actor_id ON public.audit_logs(actor_id, created_at DESC);

-- =============================================================================
-- 4. PUBLIC-SAFE VIEW FOR EQUIPMENT OWNERS (EXCLUDES EMAIL & PHONE)
-- =============================================================================

CREATE OR REPLACE VIEW public.owner_public_profiles AS
SELECT
    p.id,
    p.name,
    p.profile_image,
    p.is_verified,
    p.created_at
FROM public.profiles p
WHERE p.role IN ('owner', 'admin')
  AND p.status = 'active';

GRANT SELECT ON public.owner_public_profiles TO anon, authenticated;

-- =============================================================================
-- 5. TRIGGERS FOR INTEGRITY, SECURITY & UPDATED_AT
-- =============================================================================

-- 5.1 Automatically create profile on Supabase Auth signup (blocks admin self-signup)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_raw_role TEXT;
    v_role TEXT;
    v_name TEXT;
    v_phone TEXT;
BEGIN
    v_raw_role := lower(btrim(COALESCE(NEW.raw_user_meta_data->>'role', 'farmer')));
    v_role := CASE
        WHEN v_raw_role IN ('farmer', 'owner') THEN v_raw_role
        ELSE 'farmer'
    END;

    v_name := btrim(COALESCE(
        NEW.raw_user_meta_data->>'name',
        NEW.raw_user_meta_data->>'full_name',
        split_part(COALESCE(NEW.email, 'Farmer'), '@', 1)
    ));
    IF char_length(v_name) < 2 THEN
        v_name := 'User';
    END IF;
    v_name := left(v_name, 100);

    v_phone := NULLIF(btrim(COALESCE(NEW.raw_user_meta_data->>'phone', '')), '');

    INSERT INTO public.profiles (id, name, email, phone, role, status)
    VALUES (
        NEW.id,
        v_name,
        lower(NEW.email),
        v_phone,
        v_role,
        'active'
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_user();

-- 5.2 Prevent non-admin users from escalating role, status, or verification flags
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Allow service_role / postgres migrations and active admins
    IF auth.role() = 'service_role' OR current_user IN ('postgres', 'supabase_admin') OR public.is_admin() THEN
        RETURN NEW;
    END IF;

    IF NEW.id IS DISTINCT FROM OLD.id THEN
        RAISE EXCEPTION 'Cannot change profile id';
    END IF;

    IF NEW.role IS DISTINCT FROM OLD.role THEN
        RAISE EXCEPTION 'Only administrators can change user role';
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        RAISE EXCEPTION 'Only administrators can change account status';
    END IF;

    IF NEW.is_verified IS DISTINCT FROM OLD.is_verified THEN
        RAISE EXCEPTION 'Only administrators can change verification status';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_protect_fields
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_profile_privileged_fields();

-- 5.3 Prevent equipment owners from self-approving listings
CREATE OR REPLACE FUNCTION public.protect_equipment_approval_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.role() = 'service_role' OR current_user IN ('postgres', 'supabase_admin') OR public.is_admin() THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        NEW.listing_status := 'pending';
        NEW.approved_by := NULL;
        NEW.approved_at := NULL;
        NEW.rejection_reason := NULL;
        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.owner_id IS DISTINCT FROM OLD.owner_id THEN
            RAISE EXCEPTION 'Cannot transfer equipment ownership';
        END IF;

        IF NEW.listing_status IS DISTINCT FROM OLD.listing_status
           OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
           OR NEW.approved_at IS DISTINCT FROM OLD.approved_at
           OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason THEN
            RAISE EXCEPTION 'Only administrators can change equipment approval status';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_equipment_protect_approval
    BEFORE INSERT OR UPDATE ON public.equipment
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_equipment_approval_fields();

-- 5.4 Validate review integrity against a completed booking
CREATE OR REPLACE FUNCTION public.validate_review_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_booking RECORD;
BEGIN
    SELECT id, equipment_id, farmer_id, status
    INTO v_booking
    FROM public.bookings
    WHERE id = NEW.booking_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking not found for review';
    END IF;

    IF v_booking.status <> 'completed' THEN
        RAISE EXCEPTION 'Only completed bookings can be reviewed';
    END IF;

    IF v_booking.farmer_id <> NEW.farmer_id OR v_booking.equipment_id <> NEW.equipment_id THEN
        RAISE EXCEPTION 'Review farmer_id and equipment_id must match the booking';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_reviews_validate_booking
    BEFORE INSERT ON public.reviews
    FOR EACH ROW
    EXECUTE FUNCTION public.validate_review_booking();

-- 5.5 Enforce valid booking status transitions and protect financial/interval fields
CREATE OR REPLACE FUNCTION public.validate_booking_status_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.role() <> 'service_role'
       AND current_user NOT IN ('postgres', 'supabase_admin')
       AND NOT public.is_admin() THEN
        IF NEW.id IS DISTINCT FROM OLD.id
           OR NEW.equipment_id IS DISTINCT FROM OLD.equipment_id
           OR NEW.farmer_id IS DISTINCT FROM OLD.farmer_id
           OR NEW.start_at IS DISTINCT FROM OLD.start_at
           OR NEW.end_at IS DISTINCT FROM OLD.end_at
           OR NEW.rental_type IS DISTINCT FROM OLD.rental_type
           OR NEW.unit_price IS DISTINCT FROM OLD.unit_price
           OR NEW.total_price IS DISTINCT FROM OLD.total_price
           OR NEW.payment_status IS DISTINCT FROM OLD.payment_status
           OR NEW.expires_at IS DISTINCT FROM OLD.expires_at THEN
            RAISE EXCEPTION 'Only server or administrators can modify booking terms or payment status';
        END IF;
    END IF;

    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF OLD.status IN ('cancelled', 'completed') THEN
            RAISE EXCEPTION 'Booking is already % and cannot be modified', OLD.status;
        END IF;

        IF OLD.status = 'pending' AND NEW.status NOT IN ('confirmed', 'cancelled') THEN
            RAISE EXCEPTION 'Pending booking can only transition to confirmed or cancelled';
        END IF;

        IF OLD.status = 'confirmed' AND NEW.status NOT IN ('completed', 'cancelled') THEN
            RAISE EXCEPTION 'Confirmed booking can only transition to completed or cancelled';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_bookings_validate_transition
    BEFORE UPDATE ON public.bookings
    FOR EACH ROW
    EXECUTE FUNCTION public.validate_booking_status_transition();

-- 5.5b Restrict user notification updates to is_read only
CREATE OR REPLACE FUNCTION public.protect_notification_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.role() = 'service_role'
       OR current_user IN ('postgres', 'supabase_admin')
       OR public.is_admin() THEN
        RETURN NEW;
    END IF;

    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.title IS DISTINCT FROM OLD.title
       OR NEW.message IS DISTINCT FROM OLD.message
       OR NEW.type IS DISTINCT FROM OLD.type
       OR NEW.related_booking_id IS DISTINCT FROM OLD.related_booking_id
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION 'Users can only mark notifications as read';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_notifications_protect_fields
    BEFORE UPDATE ON public.notifications
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_notification_fields();

-- 5.6 updated_at triggers
CREATE TRIGGER trg_profiles_updated_at
    BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_equipment_updated_at
    BEFORE UPDATE ON public.equipment FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_bookings_updated_at
    BEFORE UPDATE ON public.bookings FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_payments_updated_at
    BEFORE UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_owner_payment_accounts_updated_at
    BEFORE UPDATE ON public.owner_payment_accounts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_complaints_updated_at
    BEFORE UPDATE ON public.complaints FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_user_verifications_updated_at
    BEFORE UPDATE ON public.user_verifications FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- =============================================================================
-- 6. SERVER-ONLY BOOKING CREATION RPC (TRANSACTION & CONCURRENCY SAFE)
-- =============================================================================

CREATE OR REPLACE FUNCTION public.create_booking(
    p_farmer_id UUID,
    p_equipment_id UUID,
    p_start_at TIMESTAMPTZ,
    p_end_at TIMESTAMPTZ,
    p_rental_type TEXT
)
RETURNS public.bookings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_farmer RECORD;
    v_equipment RECORD;
    v_owner_name TEXT;
    v_units NUMERIC;
    v_unit_price NUMERIC(10, 2);
    v_total_price NUMERIC(12, 2);
    v_booking public.bookings;
    v_blocked_exists BOOLEAN;
BEGIN
    IF p_farmer_id IS NULL OR p_equipment_id IS NULL OR p_start_at IS NULL OR p_end_at IS NULL THEN
        RAISE EXCEPTION 'Farmer, equipment, start time, and end time are required';
    END IF;

    IF p_end_at <= p_start_at THEN
        RAISE EXCEPTION 'End time must be after start time';
    END IF;

    IF p_rental_type NOT IN ('hourly', 'daily') THEN
        RAISE EXCEPTION 'Rental type must be hourly or daily';
    END IF;

    -- Verify farmer account
    SELECT id, name, role, status
    INTO v_farmer
    FROM public.profiles
    WHERE id = p_farmer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Farmer profile not found';
    END IF;

    IF v_farmer.status <> 'active' THEN
        RAISE EXCEPTION 'Your account is not active';
    END IF;

    IF v_farmer.role <> 'farmer' THEN
        RAISE EXCEPTION 'Only farmers can create bookings';
    END IF;

    -- Lock equipment row during booking check/insert
    SELECT *
    INTO v_equipment
    FROM public.equipment
    WHERE id = p_equipment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Equipment not found';
    END IF;

    IF v_equipment.listing_status <> 'approved' OR v_equipment.is_available IS NOT TRUE THEN
        RAISE EXCEPTION 'Equipment is not available for booking';
    END IF;

    IF v_equipment.owner_id = p_farmer_id THEN
        RAISE EXCEPTION 'You cannot book your own equipment';
    END IF;

    IF v_equipment.rental_type <> 'both' AND v_equipment.rental_type <> p_rental_type THEN
        RAISE EXCEPTION 'Selected rental type (%) is not supported for this equipment', p_rental_type;
    END IF;

    -- Check owner-defined blackout windows
    SELECT EXISTS (
        SELECT 1
        FROM public.equipment_availability ea
        WHERE ea.equipment_id = p_equipment_id
          AND ea.is_available = FALSE
          AND tstzrange(ea.start_at, ea.end_at, '[)') && tstzrange(p_start_at, p_end_at, '[)')
    )
    INTO v_blocked_exists;

    IF v_blocked_exists THEN
        RAISE EXCEPTION 'Equipment is blocked by the owner during this period';
    END IF;

    -- Calculate pricing from authoritative equipment rates
    IF p_rental_type = 'hourly' THEN
        v_unit_price := v_equipment.price_per_hour;
        v_units := GREATEST(1, CEIL(EXTRACT(EPOCH FROM (p_end_at - p_start_at)) / 3600.0));
    ELSE
        v_unit_price := v_equipment.price_per_day;
        v_units := GREATEST(1, CEIL(EXTRACT(EPOCH FROM (p_end_at - p_start_at)) / 86400.0));
    END IF;

    IF v_unit_price <= 0 THEN
        RAISE EXCEPTION 'Equipment price for % rental is not configured', p_rental_type;
    END IF;

    v_total_price := ROUND((v_unit_price * v_units)::NUMERIC, 2);

    -- Insert booking (GIST exclusion constraint prevents concurrent overlapping bookings)
    INSERT INTO public.bookings (
        equipment_id,
        farmer_id,
        start_at,
        end_at,
        rental_type,
        unit_price,
        total_price,
        status,
        payment_status,
        expires_at
    )
    VALUES (
        p_equipment_id,
        p_farmer_id,
        p_start_at,
        p_end_at,
        p_rental_type,
        v_unit_price,
        v_total_price,
        'pending',
        'unpaid',
        now() + interval '24 hours'
    )
    RETURNING * INTO v_booking;

    SELECT name INTO v_owner_name
    FROM public.profiles
    WHERE id = v_equipment.owner_id;

    -- Create notifications for both farmer and owner
    INSERT INTO public.notifications (user_id, title, message, type, related_booking_id)
    VALUES
    (
        p_farmer_id,
        'Booking Request Sent',
        format(
            'Your %s booking request for %s has been sent to %s. Total: Rs. %s.',
            p_rental_type,
            v_equipment.name,
            COALESCE(v_owner_name, 'Owner'),
            v_total_price
        ),
        'booking',
        v_booking.id
    ),
    (
        v_equipment.owner_id,
        'New Booking Request',
        format(
            '%s requested your %s (%s). Total: Rs. %s.',
            v_farmer.name,
            v_equipment.name,
            p_rental_type,
            v_total_price
        ),
        'booking',
        v_booking.id
    );

    RETURN v_booking;
END;
$$;

-- Lock down booking creation RPC to trusted Express backend (service_role)
REVOKE ALL ON FUNCTION public.create_booking(UUID, UUID, TIMESTAMPTZ, TIMESTAMPTZ, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_booking(UUID, UUID, TIMESTAMPTZ, TIMESTAMPTZ, TEXT) TO service_role;

-- =============================================================================
-- 7. ROW LEVEL SECURITY (RLS) & TABLE PRIVILEGES
-- =============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.equipment ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.equipment_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.equipment_availability ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.owner_payment_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.complaints ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_verifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maintenance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Least-privilege role grants (paired with RLS policies below)
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT SELECT ON public.equipment, public.equipment_images, public.equipment_availability, public.reviews TO anon;
GRANT SELECT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.equipment, public.equipment_images, public.equipment_availability, public.maintenance_records TO authenticated;
GRANT SELECT, UPDATE ON public.bookings, public.notifications TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.owner_payment_accounts TO authenticated;
GRANT SELECT ON public.payments, public.audit_logs TO authenticated;
GRANT SELECT, INSERT, DELETE ON public.reviews TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.complaints, public.user_verifications TO authenticated;

GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;

-- -----------------------------------------------------------------------------
-- 7.1 PROFILES POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY profiles_select_own_or_admin
    ON public.profiles FOR SELECT
    TO authenticated
    USING (id = auth.uid() OR public.is_admin());

CREATE POLICY profiles_update_own_or_admin
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (id = auth.uid() OR public.is_admin())
    WITH CHECK (id = auth.uid() OR public.is_admin());

-- -----------------------------------------------------------------------------
-- 7.2 EQUIPMENT POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY equipment_select_public_approved
    ON public.equipment FOR SELECT
    TO anon, authenticated
    USING (
        (listing_status = 'approved' AND is_available = TRUE)
        OR owner_id = auth.uid()
        OR public.is_admin()
    );

CREATE POLICY equipment_insert_owner_or_admin
    ON public.equipment FOR INSERT
    TO authenticated
    WITH CHECK (
        public.is_active_owner()
        AND (owner_id = auth.uid() OR public.is_admin())
    );

CREATE POLICY equipment_update_owner_or_admin
    ON public.equipment FOR UPDATE
    TO authenticated
    USING (owner_id = auth.uid() OR public.is_admin())
    WITH CHECK (owner_id = auth.uid() OR public.is_admin());

CREATE POLICY equipment_delete_owner_or_admin
    ON public.equipment FOR DELETE
    TO authenticated
    USING (owner_id = auth.uid() OR public.is_admin());

-- -----------------------------------------------------------------------------
-- 7.3 EQUIPMENT IMAGES POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY equipment_images_select_visible
    ON public.equipment_images FOR SELECT
    TO anon, authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id
              AND (
                  (e.listing_status = 'approved' AND e.is_available = TRUE)
                  OR e.owner_id = auth.uid()
                  OR public.is_admin()
              )
        )
    );

CREATE POLICY equipment_images_manage_owner_or_admin
    ON public.equipment_images FOR ALL
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id
              AND (e.owner_id = auth.uid() OR public.is_admin())
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id
              AND (e.owner_id = auth.uid() OR public.is_admin())
        )
    );

-- -----------------------------------------------------------------------------
-- 7.4 EQUIPMENT AVAILABILITY POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY equipment_availability_select_visible
    ON public.equipment_availability FOR SELECT
    TO anon, authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id
              AND (
                  (e.listing_status = 'approved' AND e.is_available = TRUE)
                  OR e.owner_id = auth.uid()
                  OR public.is_admin()
              )
        )
    );

CREATE POLICY equipment_availability_manage_owner_or_admin
    ON public.equipment_availability FOR ALL
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id
              AND (e.owner_id = auth.uid() OR public.is_admin())
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id
              AND (e.owner_id = auth.uid() OR public.is_admin())
        )
    );

-- -----------------------------------------------------------------------------
-- 7.5 BOOKINGS POLICIES (INSERT restricted to service_role via create_booking RPC)
-- -----------------------------------------------------------------------------
CREATE POLICY bookings_select_participants_or_admin
    ON public.bookings FOR SELECT
    TO authenticated
    USING (
        farmer_id = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id AND e.owner_id = auth.uid()
        )
        OR public.is_admin()
    );

CREATE POLICY bookings_update_participants_or_admin
    ON public.bookings FOR UPDATE
    TO authenticated
    USING (
        farmer_id = auth.uid()
        OR EXISTS (
            SELECT 1 FROM public.equipment e
            WHERE e.id = equipment_id AND e.owner_id = auth.uid()
        )
        OR public.is_admin()
    )
    WITH CHECK (
        public.is_admin()
        OR (
            farmer_id = auth.uid()
            AND status = 'cancelled'
        )
        OR (
            EXISTS (
                SELECT 1 FROM public.equipment e
                WHERE e.id = equipment_id AND e.owner_id = auth.uid()
            )
            AND status IN ('confirmed', 'cancelled', 'completed')
        )
    );

-- -----------------------------------------------------------------------------
-- 7.6 OWNER PAYMENT ACCOUNTS & PAYMENTS POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY owner_payment_accounts_select_authorized
    ON public.owner_payment_accounts FOR SELECT
    TO authenticated
    USING (
        owner_id = auth.uid()
        OR public.is_admin()
        OR EXISTS (
            SELECT 1
            FROM public.bookings b
            JOIN public.equipment e ON e.id = b.equipment_id
            WHERE b.farmer_id = auth.uid()
              AND e.owner_id = owner_payment_accounts.owner_id
              AND b.status IN ('pending', 'confirmed', 'completed')
        )
    );

CREATE POLICY owner_payment_accounts_manage_own
    ON public.owner_payment_accounts FOR ALL
    TO authenticated
    USING (
        (owner_id = auth.uid() AND public.is_active_owner())
        OR public.is_admin()
    )
    WITH CHECK (
        (owner_id = auth.uid() AND public.is_active_owner())
        OR public.is_admin()
    );

CREATE POLICY payments_select_participants_or_admin
    ON public.payments FOR SELECT
    TO authenticated
    USING (
        user_id = auth.uid()
        OR owner_id = auth.uid()
        OR public.is_admin()
    );

-- -----------------------------------------------------------------------------
-- 7.7 REVIEWS POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY reviews_select_public
    ON public.reviews FOR SELECT
    TO anon, authenticated
    USING (TRUE);

CREATE POLICY reviews_insert_farmer_completed_booking
    ON public.reviews FOR INSERT
    TO authenticated
    WITH CHECK (
        farmer_id = auth.uid()
        AND EXISTS (
            SELECT 1
            FROM public.bookings b
            WHERE b.id = booking_id
              AND b.equipment_id = equipment_id
              AND b.farmer_id = auth.uid()
              AND b.status = 'completed'
        )
    );

CREATE POLICY reviews_delete_admin
    ON public.reviews FOR DELETE
    TO authenticated
    USING (public.is_admin());

-- -----------------------------------------------------------------------------
-- 7.8 NOTIFICATIONS POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY notifications_select_own_or_admin
    ON public.notifications FOR SELECT
    TO authenticated
    USING (user_id = auth.uid() OR public.is_admin());

CREATE POLICY notifications_update_own_or_admin
    ON public.notifications FOR UPDATE
    TO authenticated
    USING (user_id = auth.uid() OR public.is_admin())
    WITH CHECK (user_id = auth.uid() OR public.is_admin());

-- -----------------------------------------------------------------------------
-- 7.9 COMPLAINTS POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY complaints_select_own_or_admin
    ON public.complaints FOR SELECT
    TO authenticated
    USING (
        reporter_id = auth.uid()
        OR reported_user_id = auth.uid()
        OR public.is_admin()
    );

CREATE POLICY complaints_insert_reporter
    ON public.complaints FOR INSERT
    TO authenticated
    WITH CHECK (reporter_id = auth.uid());

CREATE POLICY complaints_update_admin_only
    ON public.complaints FOR UPDATE
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- -----------------------------------------------------------------------------
-- 7.10 USER VERIFICATIONS POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY user_verifications_select_own_or_admin
    ON public.user_verifications FOR SELECT
    TO authenticated
    USING (user_id = auth.uid() OR public.is_admin());

CREATE POLICY user_verifications_insert_own
    ON public.user_verifications FOR INSERT
    TO authenticated
    WITH CHECK (
        user_id = auth.uid()
        AND status = 'pending'
        AND reviewed_by IS NULL
        AND reviewed_at IS NULL
    );

CREATE POLICY user_verifications_update_admin_only
    ON public.user_verifications FOR UPDATE
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- -----------------------------------------------------------------------------
-- 7.11 MAINTENANCE RECORDS POLICIES
-- -----------------------------------------------------------------------------
CREATE POLICY maintenance_records_owner_or_admin
    ON public.maintenance_records FOR ALL
    TO authenticated
    USING (
        owner_id = auth.uid()
        OR public.is_admin()
    )
    WITH CHECK (
        (
            owner_id = auth.uid()
            AND EXISTS (
                SELECT 1 FROM public.equipment e
                WHERE e.id = equipment_id AND e.owner_id = auth.uid()
            )
        )
        OR public.is_admin()
    );

-- -----------------------------------------------------------------------------
-- 7.12 AUDIT LOGS POLICIES (Reads for admins, writes from service_role)
-- -----------------------------------------------------------------------------
CREATE POLICY audit_logs_select_admin_only
    ON public.audit_logs FOR SELECT
    TO authenticated
    USING (public.is_admin());

-- =============================================================================
-- 8. SUPABASE STORAGE BUCKETS & ACCESS POLICIES
-- =============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
(
    'equipment-images',
    'equipment-images',
    TRUE,
    5242880, -- 5 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
),
(
    'verification-documents',
    'verification-documents',
    FALSE,
    10485760, -- 10 MB
    ARRAY['image/jpeg', 'image/png', 'application/pdf']
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Equipment Images Bucket Policies (Path convention: <owner_uuid>/<equipment_uuid>/<filename>)
DROP POLICY IF EXISTS "Equipment images are publicly readable" ON storage.objects;
CREATE POLICY "Equipment images are publicly readable"
    ON storage.objects FOR SELECT
    TO anon, authenticated
    USING (bucket_id = 'equipment-images');

DROP POLICY IF EXISTS "Owners can upload own equipment images" ON storage.objects;
CREATE POLICY "Owners can upload own equipment images"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'equipment-images'
        AND public.is_active_owner()
        AND (storage.foldername(name))[1] = auth.uid()::TEXT
    );

DROP POLICY IF EXISTS "Owners can update own equipment images" ON storage.objects;
CREATE POLICY "Owners can update own equipment images"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (
        bucket_id = 'equipment-images'
        AND (
            (storage.foldername(name))[1] = auth.uid()::TEXT
            OR public.is_admin()
        )
    );

DROP POLICY IF EXISTS "Owners can delete own equipment images" ON storage.objects;
CREATE POLICY "Owners can delete own equipment images"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'equipment-images'
        AND (
            (storage.foldername(name))[1] = auth.uid()::TEXT
            OR public.is_admin()
        )
    );

-- Verification Documents Bucket Policies (Path convention: <user_uuid>/<filename>)
DROP POLICY IF EXISTS "Users and admins can view verification documents" ON storage.objects;
CREATE POLICY "Users and admins can view verification documents"
    ON storage.objects FOR SELECT
    TO authenticated
    USING (
        bucket_id = 'verification-documents'
        AND (
            (storage.foldername(name))[1] = auth.uid()::TEXT
            OR public.is_admin()
        )
    );

DROP POLICY IF EXISTS "Users can upload own verification documents" ON storage.objects;
CREATE POLICY "Users can upload own verification documents"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'verification-documents'
        AND (storage.foldername(name))[1] = auth.uid()::TEXT
    );

DROP POLICY IF EXISTS "Users and admins can delete verification documents" ON storage.objects;
CREATE POLICY "Users and admins can delete verification documents"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'verification-documents'
        AND (
            (storage.foldername(name))[1] = auth.uid()::TEXT
            OR public.is_admin()
        )
    );

-- =============================================================================
-- 9. REALTIME PUBLICATION (NOTIFICATIONS & BOOKINGS)
-- =============================================================================

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        IF NOT EXISTS (
            SELECT 1 FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = 'notifications'
        ) THEN
            ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = 'bookings'
        ) THEN
            ALTER PUBLICATION supabase_realtime ADD TABLE public.bookings;
        END IF;
    END IF;
END;
$$;

COMMIT;
