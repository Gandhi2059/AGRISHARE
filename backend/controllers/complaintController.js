const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

const createComplaint = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const subject = clean(req.body?.subject);
        const description = clean(req.body?.description);
        const bookingId = clean(req.body?.booking_id);
        const equipmentId = clean(req.body?.equipment_id);
        const reportedUserId = clean(req.body?.reported_user_id);

        if (!subject || subject.length < 3 || subject.length > 200) {
            return res.status(400).json({
                message: "Subject must be between 3 and 200 characters"
            });
        }

        if (!description || description.length < 10) {
            return res.status(400).json({
                message: "Description must be at least 10 characters"
            });
        }

        if (bookingId && !isUuid(bookingId)) {
            return res.status(400).json({ message: "Invalid booking_id" });
        }
        if (equipmentId && !isUuid(equipmentId)) {
            return res.status(400).json({ message: "Invalid equipment_id" });
        }
        if (reportedUserId && !isUuid(reportedUserId)) {
            return res.status(400).json({ message: "Invalid reported_user_id" });
        }

        if (bookingId && req.user.role !== "admin") {
            const { data: booking, error: bookingErr } = await supabaseAdmin
                .from("bookings")
                .select("id, farmer_id, equipment_id")
                .eq("id", bookingId)
                .maybeSingle();

            if (bookingErr) throw bookingErr;
            if (!booking) {
                return res.status(404).json({ message: "Booking not found" });
            }

            let isOwner = false;
            if (booking.farmer_id !== req.user.id) {
                const { data: eq } = await supabaseAdmin
                    .from("equipment")
                    .select("owner_id")
                    .eq("id", booking.equipment_id)
                    .maybeSingle();
                isOwner = eq?.owner_id === req.user.id;
            }

            if (booking.farmer_id !== req.user.id && !isOwner) {
                return res.status(403).json({
                    message: "You can only file booking complaints for your own bookings"
                });
            }
        }

        const { data: complaint, error } = await supabaseAdmin
            .from("complaints")
            .insert({
                booking_id: bookingId,
                equipment_id: equipmentId,
                reporter_id: req.user.id,
                reported_user_id: reportedUserId,
                subject,
                description,
                status: "open"
            })
            .select("*")
            .single();

        if (error) throw error;

        return res.status(201).json({
            message: "Complaint submitted successfully",
            complaint
        });
    } catch (error) {
        return next(error);
    }
};

const getMyComplaints = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("complaints")
            .select("*")
            .eq("reporter_id", req.user.id)
            .order("created_at", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    createComplaint,
    getMyComplaints
};
