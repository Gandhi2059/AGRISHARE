const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

const parseBookingInterval = (body) => {
    const rawStart = body.start_at || body.start_date;
    const rawEnd = body.end_at || body.end_date;

    if (!rawStart || !rawEnd) {
        return { error: "Equipment and booking dates/times are required" };
    }

    const normalizeIso = (value) => {
        const str = String(value).trim();
        if (/^\d{4}-\d{2}-\d{2}$/.test(str)) {
            return `${str}T00:00:00.000Z`;
        }
        return str;
    };

    const start = new Date(normalizeIso(rawStart));
    const end = new Date(normalizeIso(rawEnd));

    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime())) {
        return { error: "Invalid booking start or end time" };
    }

    if (end <= start) {
        return { error: "End time must be after start time" };
    }

    const rentalType = clean(body.rental_type)
        ? String(body.rental_type).trim().toLowerCase()
        : "daily";

    if (!["hourly", "daily"].includes(rentalType)) {
        return { error: "Rental type must be hourly or daily" };
    }

    return {
        startAt: start.toISOString(),
        endAt: end.toISOString(),
        rentalType
    };
};

const addBookingNotification = async ({
    userId,
    title,
    message,
    bookingId
}) => {
    const { error } = await supabaseAdmin.from("notifications").insert({
        user_id: userId,
        title,
        message,
        type: "booking",
        related_booking_id: bookingId || null
    });

    if (error) {
        console.error("Notification insert failed:", error.message);
    }
};

const mapRpcBookingError = (error) => {
    const msg = error?.message || "Failed to create booking";
    if (
        error?.code === "23P01" ||
        /exclusion|overlap|already booked|blocked/i.test(msg)
    ) {
        return { status: 409, message: "Equipment is already booked or blocked for these times" };
    }
    if (/not found/i.test(msg)) {
        return { status: 404, message: msg };
    }
    if (/only farmers/i.test(msg)) {
        return { status: 403, message: msg };
    }
    return { status: 400, message: msg };
};

// =============================================================================
// CREATE BOOKING - FARMER ONLY (VIA TRANSACTION-SAFE RPC)
// =============================================================================
const createBooking = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { equipment_id } = req.body;
        if (!isUuid(equipment_id)) {
            return res.status(400).json({ message: "Valid equipment_id is required" });
        }

        const interval = parseBookingInterval(req.body);
        if (interval.error) {
            return res.status(400).json({ message: interval.error });
        }

        const { data, error } = await supabaseAdmin.rpc("create_booking", {
            p_farmer_id: req.user.id,
            p_equipment_id: equipment_id,
            p_start_at: interval.startAt,
            p_end_at: interval.endAt,
            p_rental_type: interval.rentalType
        });

        if (error) {
            const mapped = mapRpcBookingError(error);
            return res.status(mapped.status).json({ message: mapped.message });
        }

        return res.status(201).json({
            message: "Booking created successfully",
            bookingId: data.id,
            totalPrice: data.total_price,
            booking: data
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GET FARMER BOOKINGS
// =============================================================================
const getMyBookings = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data: bookings, error } = await supabaseAdmin
            .from("bookings")
            .select("*")
            .eq("farmer_id", req.user.id)
            .order("created_at", { ascending: false });

        if (error) throw error;
        if (!bookings || bookings.length === 0) {
            return res.json([]);
        }

        const equipmentIds = [...new Set(bookings.map((b) => b.equipment_id))];
        const { data: equipmentList, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id, name, type, location, price_per_hour, price_per_day")
            .in("id", equipmentIds);

        if (eqError) throw eqError;

        const ownerIds = [...new Set((equipmentList || []).map((e) => e.owner_id))];
        const [ownersRes, imagesRes] = await Promise.all([
            supabaseAdmin
                .from("profiles")
                .select("id, name, phone, email")
                .in("id", ownerIds),
            supabaseAdmin
                .from("equipment_images")
                .select("equipment_id, storage_path, is_primary")
                .in("equipment_id", equipmentIds)
                .order("is_primary", { ascending: false })
        ]);

        if (ownersRes.error) throw ownersRes.error;
        if (imagesRes.error) throw imagesRes.error;

        const eqMap = new Map((equipmentList || []).map((e) => [e.id, e]));
        const ownerMap = new Map((ownersRes.data || []).map((o) => [o.id, o]));
        const imageMap = new Map();
        for (const img of imagesRes.data || []) {
            if (!imageMap.has(img.equipment_id)) {
                const { data: pub } = supabaseAdmin.storage
                    .from("equipment-images")
                    .getPublicUrl(img.storage_path);
                imageMap.set(img.equipment_id, pub?.publicUrl || null);
            }
        }

        const enriched = bookings.map((b) => {
            const eq = eqMap.get(b.equipment_id);
            const owner = eq ? ownerMap.get(eq.owner_id) : null;
            // Reveal owner contact phone only after booking is confirmed or completed.
            const revealContact = ["confirmed", "completed"].includes(b.status);

            return {
                ...b,
                start_date: b.start_at,
                end_date: b.end_at,
                equipment_name: eq?.name || "Equipment",
                equipment_type: eq?.type || "",
                location: eq?.location || "",
                price_per_hour: eq?.price_per_hour || 0,
                price_per_day: eq?.price_per_day || 0,
                image_url: imageMap.get(b.equipment_id) || null,
                owner_id: eq?.owner_id || null,
                owner_name: owner?.name || "Owner",
                owner_phone: revealContact ? owner?.phone || null : null
            };
        });

        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GET OWNER BOOKINGS
// =============================================================================
const getOwnerBookings = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data: ownedEquipment, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, name, type, location, price_per_hour, price_per_day")
            .eq("owner_id", req.user.id);

        if (eqError) throw eqError;
        if (!ownedEquipment || ownedEquipment.length === 0) {
            return res.json([]);
        }

        const equipmentIds = ownedEquipment.map((e) => e.id);
        const eqMap = new Map(ownedEquipment.map((e) => [e.id, e]));

        const { data: bookings, error } = await supabaseAdmin
            .from("bookings")
            .select("*")
            .in("equipment_id", equipmentIds)
            .order("created_at", { ascending: false });

        if (error) throw error;
        if (!bookings || bookings.length === 0) {
            return res.json([]);
        }

        const farmerIds = [...new Set(bookings.map((b) => b.farmer_id))];
        const bookingIds = bookings.map((b) => b.id);

        const [farmersRes, paymentsRes] = await Promise.all([
            supabaseAdmin
                .from("profiles")
                .select("id, name, phone, email")
                .in("id", farmerIds),
            supabaseAdmin
                .from("payments")
                .select("id, booking_id, provider, farmer_reference, amount, status, created_at")
                .in("booking_id", bookingIds)
                .order("created_at", { ascending: false })
        ]);

        if (farmersRes.error) throw farmersRes.error;
        if (paymentsRes.error) throw paymentsRes.error;

        const farmerMap = new Map((farmersRes.data || []).map((f) => [f.id, f]));
        const latestPaymentMap = new Map();
        for (const p of paymentsRes.data || []) {
            if (!latestPaymentMap.has(p.booking_id)) {
                latestPaymentMap.set(p.booking_id, p);
            }
        }

        const enriched = bookings.map((b) => {
            const eq = eqMap.get(b.equipment_id);
            const farmer = farmerMap.get(b.farmer_id);
            const latestPayment = latestPaymentMap.get(b.id) || null;

            return {
                ...b,
                start_date: b.start_at,
                end_date: b.end_at,
                equipment_name: eq?.name || "Equipment",
                equipment_type: eq?.type || "",
                location: eq?.location || "",
                price_per_hour: eq?.price_per_hour || 0,
                price_per_day: eq?.price_per_day || 0,
                farmer_name: farmer?.name || "Farmer",
                farmer_phone: farmer?.phone || null,
                farmer_email: farmer?.email || null,
                latest_payment: latestPayment
            };
        });

        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// UPDATE BOOKING STATUS
// =============================================================================
const updateBookingStatus = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid booking ID" });
        }

        const { status, cancellation_reason } = req.body;
        if (!["confirmed", "cancelled", "completed"].includes(status)) {
            return res.status(400).json({ message: "Invalid booking status" });
        }

        const { data: booking, error: fetchError } = await supabaseAdmin
            .from("bookings")
            .select("*")
            .eq("id", id)
            .single();

        if (fetchError || !booking) {
            return res.status(404).json({ message: "Booking not found" });
        }

        const { data: equipment, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, name, owner_id")
            .eq("id", booking.equipment_id)
            .single();

        if (eqError || !equipment) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        const isAdmin = req.user.role === "admin";
        const isOwner = req.user.id === equipment.owner_id;
        const isFarmer = req.user.id === booking.farmer_id;

        if (!isAdmin && !isOwner && !isFarmer) {
            return res.status(403).json({
                message: "You are not allowed to update this booking"
            });
        }

        if (booking.status === "cancelled" || booking.status === "completed") {
            return res.status(400).json({
                message: `Booking is already ${booking.status}`
            });
        }

        if (isFarmer && !isOwner && !isAdmin && status !== "cancelled") {
            return res.status(403).json({
                message: "Farmers can only cancel their own bookings"
            });
        }

        if (booking.status === "pending" && status === "completed") {
            return res.status(400).json({
                message: "A pending booking must be confirmed first"
            });
        }

        if (
            booking.status === "pending" &&
            status === "confirmed" &&
            booking.expires_at
        ) {
            const expiresAtMs = new Date(booking.expires_at).getTime();
            if (Number.isFinite(expiresAtMs) && expiresAtMs <= Date.now()) {
                return res.status(400).json({
                    message: "This booking request has expired and cannot be confirmed"
                });
            }
        }

        const updateFields = { status };
        if (status === "cancelled" && clean(cancellation_reason)) {
            updateFields.cancellation_reason = clean(cancellation_reason);
        }

        const { data: updated, error: updateError } = await supabaseAdmin
            .from("bookings")
            .update(updateFields)
            .eq("id", id)
            .select("*")
            .single();

        if (updateError) {
            return res.status(400).json({
                message: updateError.message || "Failed to update booking"
            });
        }

        if (status === "cancelled") {
            if (isFarmer && !isOwner) {
                await addBookingNotification({
                    userId: equipment.owner_id,
                    title: "Booking Cancelled",
                    message: `${req.user.name} cancelled the booking for your ${equipment.name}.`,
                    bookingId: id
                });
            } else {
                await addBookingNotification({
                    userId: booking.farmer_id,
                    title: "Booking Cancelled",
                    message: `${req.user.name} cancelled your booking for ${equipment.name}.`,
                    bookingId: id
                });
            }
        } else if (status === "confirmed") {
            await addBookingNotification({
                userId: booking.farmer_id,
                title: "Booking Confirmed",
                message: `${req.user.name} confirmed your booking for ${equipment.name}.`,
                bookingId: id
            });
        } else if (status === "completed") {
            await addBookingNotification({
                userId: booking.farmer_id,
                title: "Booking Completed",
                message: `Your booking for ${equipment.name} has been marked completed.`,
                bookingId: id
            });
        }

        return res.json({
            message: `Booking ${status} successfully`,
            booking: updated
        });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    createBooking,
    getMyBookings,
    getOwnerBookings,
    updateBookingStatus,
    parseBookingInterval,
    mapRpcBookingError
};
