const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

// =============================================================================
// GET EQUIPMENT REVIEWS (PUBLIC)
// =============================================================================
const getEquipmentReviews = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { equipmentId } = req.params;
        if (!isUuid(equipmentId)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data: reviews, error } = await supabaseAdmin
            .from("reviews")
            .select("id, booking_id, equipment_id, farmer_id, rating, comment, created_at")
            .eq("equipment_id", equipmentId)
            .order("created_at", { ascending: false });

        if (error) throw error;

        if (!reviews || reviews.length === 0) {
            return res.json([]);
        }

        const farmerIds = [...new Set(reviews.map((r) => r.farmer_id))];
        const { data: farmers, error: farmerError } = await supabaseAdmin
            .from("profiles")
            .select("id, name")
            .in("id", farmerIds);

        if (farmerError) throw farmerError;

        const farmerNameMap = new Map(
            (farmers || []).map((f) => [f.id, f.name])
        );

        const enriched = reviews.map((r) => ({
            ...r,
            farmer_name: farmerNameMap.get(r.farmer_id) || "Farmer"
        }));

        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// CREATE REVIEW - FARMER ONLY (FOR COMPLETED BOOKING)
// =============================================================================
const createReview = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { booking_id, equipment_id, rating, comment } = req.body;

        if (!isUuid(booking_id) || !isUuid(equipment_id)) {
            return res.status(400).json({
                message: "Valid booking and equipment are required"
            });
        }

        const ratingValue = Number(rating);
        if (!Number.isInteger(ratingValue) || ratingValue < 1 || ratingValue > 5) {
            return res.status(400).json({
                message: "Rating must be between 1 and 5"
            });
        }

        if (
            comment !== undefined &&
            comment !== null &&
            (typeof comment !== "string" || comment.length > 500)
        ) {
            return res.status(400).json({
                message: "Comment must be 500 characters or less"
            });
        }

        const { data: booking, error: bookingError } = await supabaseAdmin
            .from("bookings")
            .select("id, equipment_id, farmer_id, status")
            .eq("id", booking_id)
            .single();

        if (bookingError || !booking) {
            return res.status(404).json({
                message: "Booking not found"
            });
        }

        if (
            booking.farmer_id !== req.user.id ||
            booking.equipment_id !== equipment_id ||
            booking.status !== "completed"
        ) {
            return res.status(403).json({
                message: "Only completed bookings belonging to you can be reviewed"
            });
        }

        const { data: review, error: insertError } = await supabaseAdmin
            .from("reviews")
            .insert({
                booking_id,
                equipment_id,
                farmer_id: req.user.id,
                rating: ratingValue,
                comment: clean(comment)
            })
            .select("*")
            .single();

        if (insertError) {
            if (insertError.code === "23505") {
                return res.status(409).json({
                    message: "You have already reviewed this booking"
                });
            }
            throw insertError;
        }

        return res.status(201).json({
            message: "Review submitted successfully",
            review
        });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getEquipmentReviews,
    createReview
};
