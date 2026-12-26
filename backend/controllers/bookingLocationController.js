const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean, cleanCoordinate } = require("../utils/validation");

const LOCATION_RETENTION_DAYS = 30;
const VALID_SOURCES = new Set(["gps", "manual_map"]);

const isTableMissingError = (error) =>
    error?.code === "PGRST205" ||
    error?.code === "42P01" ||
    /booking_locations/i.test(error?.message || "") &&
        /could not find|does not exist/i.test(error?.message || "");

const validateFarmLocationPayload = (body) => {
    if (!body || body.consent_given !== true) {
        return {
            error: "Explicit farmer consent is required to share farm location"
        };
    }

    const rawLat = body.latitude;
    const rawLng = body.longitude;
    if (
        rawLat === undefined ||
        rawLat === null ||
        String(rawLat).trim() === "" ||
        rawLng === undefined ||
        rawLng === null ||
        String(rawLng).trim() === ""
    ) {
        return { error: "Valid latitude and longitude coordinates are required" };
    }

    const latitude = cleanCoordinate(rawLat, -90, 90);
    const longitude = cleanCoordinate(rawLng, -180, 180);
    if (latitude === undefined || latitude === null || longitude === undefined || longitude === null) {
        return {
            error: "Coordinates must be finite numbers within latitude [-90, 90] and longitude [-180, 180]"
        };
    }

    let wardNumber = null;
    if (body.ward_number !== undefined && body.ward_number !== null && String(body.ward_number).trim() !== "") {
        const parsedWard = Number(body.ward_number);
        if (!Number.isInteger(parsedWard) || parsedWard < 1 || parsedWard > 35) {
            return { error: "Ward number must be a whole number between 1 and 35" };
        }
        wardNumber = parsedWard;
    }

    const rawSource = clean(body.location_source)
        ? String(body.location_source).trim().toLowerCase()
        : "manual_map";

    if (!VALID_SOURCES.has(rawSource)) {
        return { error: "location_source must be 'gps' or 'manual_map'" };
    }

    return {
        data: {
            province: clean(body.province),
            district: clean(body.district),
            municipality: clean(body.municipality),
            ward_number: wardNumber,
            landmark: clean(body.landmark),
            latitude: Number(latitude.toFixed(6)),
            longitude: Number(longitude.toFixed(6)),
            location_source: rawSource,
            consent_given: true,
            consent_at: new Date().toISOString()
        }
    };
};

const loadBookingAndEquipment = async (bookingId) => {
    const { data: booking, error: bookingError } = await supabaseAdmin
        .from("bookings")
        .select("id, equipment_id, farmer_id, status, end_at")
        .eq("id", bookingId)
        .maybeSingle();

    if (bookingError) throw bookingError;
    if (!booking) return { errorStatus: 404, errorMessage: "Booking not found" };

    const { data: equipment, error: eqError } = await supabaseAdmin
        .from("equipment")
        .select("id, owner_id")
        .eq("id", booking.equipment_id)
        .maybeSingle();

    if (eqError) throw eqError;
    if (!equipment) return { errorStatus: 404, errorMessage: "Equipment not found" };

    return { booking, equipment };
};

const sanitizeLocationResponse = (row) => {
    if (!row) return null;
    return {
        id: row.id,
        booking_id: row.booking_id,
        province: row.province,
        district: row.district,
        municipality: row.municipality,
        ward_number: row.ward_number,
        landmark: row.landmark,
        latitude: Number(row.latitude),
        longitude: Number(row.longitude),
        location_source: row.location_source,
        consent_given: Boolean(row.consent_given),
        consent_at: row.consent_at,
        retention_until: row.retention_until,
        created_at: row.created_at,
        updated_at: row.updated_at
    };
};

// =============================================================================
// GET SHARED FARM LOCATION (BOOKING FARMER, BOOKED EQUIPMENT OWNER, OR ADMIN)
// =============================================================================
const getBookingLocation = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid booking ID" });
        }

        const ctx = await loadBookingAndEquipment(id);
        if (ctx.errorStatus) {
            return res.status(ctx.errorStatus).json({ message: ctx.errorMessage });
        }

        const isAdmin = req.user.role === "admin";
        const isFarmer = req.user.id === ctx.booking.farmer_id;
        const isOwner = req.user.id === ctx.equipment.owner_id;

        if (!isAdmin && !isFarmer && !isOwner) {
            return res.status(403).json({
                message: "You are not authorized to view this booking's farm location"
            });
        }

        const { data: location, error } = await supabaseAdmin
            .from("booking_locations")
            .select("*")
            .eq("booking_id", id)
            .maybeSingle();

        if (error) {
            if (isTableMissingError(error)) {
                return res.status(503).json({
                    message:
                        "Farm location storage table is pending migration (20261226120000_booking_farm_locations.sql)."
                });
            }
            throw error;
        }

        return res.json({
            booking_id: id,
            location: sanitizeLocationResponse(location)
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// SAVE / UPDATE FARM LOCATION (BOOKING FARMER ONLY, WHILE PENDING)
// =============================================================================
const upsertBookingLocation = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid booking ID" });
        }

        const validation = validateFarmLocationPayload(req.body);
        if (validation.error) {
            return res.status(400).json({ message: validation.error });
        }

        const ctx = await loadBookingAndEquipment(id);
        if (ctx.errorStatus) {
            return res.status(ctx.errorStatus).json({ message: ctx.errorMessage });
        }

        if (req.user.id !== ctx.booking.farmer_id) {
            return res.status(403).json({
                message: "Only the farmer who created this booking can share or update its location"
            });
        }

        if (ctx.booking.status !== "pending") {
            return res.status(400).json({
                message: "Farm location can only be added or corrected before the owner accepts the booking"
            });
        }

        const endMs = new Date(ctx.booking.end_at || Date.now()).getTime();
        const retentionBase = Number.isFinite(endMs) ? Math.max(Date.now(), endMs) : Date.now();
        const retentionUntil = new Date(
            retentionBase + LOCATION_RETENTION_DAYS * 24 * 60 * 60 * 1000
        ).toISOString();

        const payload = {
            booking_id: id,
            farmer_id: ctx.booking.farmer_id,
            owner_id: ctx.equipment.owner_id,
            retention_until: retentionUntil,
            ...validation.data
        };

        const { data: saved, error } = await supabaseAdmin
            .from("booking_locations")
            .upsert(payload, { onConflict: "booking_id" })
            .select("*")
            .single();

        if (error) {
            if (isTableMissingError(error)) {
                return res.status(503).json({
                    message:
                        "Farm location storage table is pending migration (20261226120000_booking_farm_locations.sql)."
                });
            }
            throw error;
        }

        return res.status(200).json({
            message: "Farm location saved successfully",
            location: sanitizeLocationResponse(saved)
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// DELETE / REVOKE SHARED FARM LOCATION (BOOKING FARMER OR ADMIN)
// =============================================================================
const deleteBookingLocation = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid booking ID" });
        }

        const ctx = await loadBookingAndEquipment(id);
        if (ctx.errorStatus) {
            return res.status(ctx.errorStatus).json({ message: ctx.errorMessage });
        }

        const isAdmin = req.user.role === "admin";
        const isFarmer = req.user.id === ctx.booking.farmer_id;

        if (!isAdmin && !isFarmer) {
            return res.status(403).json({
                message: "Only the farmer who shared this location or an admin can delete it"
            });
        }

        const { error } = await supabaseAdmin
            .from("booking_locations")
            .delete()
            .eq("booking_id", id);

        if (error) {
            if (isTableMissingError(error)) {
                return res.status(503).json({
                    message:
                        "Farm location storage table is pending migration (20261226120000_booking_farm_locations.sql)."
                });
            }
            throw error;
        }

        return res.json({
            message: "Shared farm location removed successfully"
        });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getBookingLocation,
    upsertBookingLocation,
    deleteBookingLocation,
    validateFarmLocationPayload
};
