const { supabaseAdmin } = require("../config/supabase");

const DEFAULT_INTERVAL_MS = 5 * 60 * 1000; // every 5 minutes

const expireStalePendingBookingsOnce = async () => {
    if (!supabaseAdmin) {
        return { skipped: true, expiredCount: 0 };
    }

    // Prefer the database-level SECURITY DEFINER RPC when migrated.
    const { data, error } = await supabaseAdmin.rpc("expire_stale_pending_bookings");
    if (!error) {
        return { expiredCount: Number(data || 0), usedRpc: true };
    }

    const rpcMissing =
        error.code === "PGRST202" ||
        error.code === "42883" ||
        /could not find the function/i.test(error.message || "");

    if (!rpcMissing) {
        console.error("Booking expiry RPC failed:", error.message);
        return { expiredCount: 0, usedRpc: true, error: error.message };
    }

    // Fallback when migration 20261220023000 has not been pushed yet.
    const nowIso = new Date().toISOString();
    const { data: expiredRows, error: updateError } = await supabaseAdmin
        .from("bookings")
        .update({
            status: "cancelled",
            cancellation_reason: "Automatically expired after pending window elapsed"
        })
        .eq("status", "pending")
        .not("expires_at", "is", null)
        .lte("expires_at", nowIso)
        .select("id, equipment_id, farmer_id");

    if (updateError) {
        console.error("Booking expiry sweep failed:", updateError.message);
        return { expiredCount: 0, error: updateError.message };
    }

    const rows = expiredRows || [];
    if (rows.length > 0) {
        const eqIds = [...new Set(rows.map((r) => r.equipment_id))];
        const { data: eqList } = await supabaseAdmin
            .from("equipment")
            .select("id, name, owner_id")
            .in("id", eqIds);
        const eqMap = new Map((eqList || []).map((e) => [e.id, e]));

        const notifications = [];
        for (const row of rows) {
            const eq = eqMap.get(row.equipment_id);
            notifications.push({
                user_id: row.farmer_id,
                title: "Booking Request Expired",
                message: `Your pending booking request for ${eq?.name || "equipment"} expired before owner confirmation.`,
                type: "booking",
                related_booking_id: row.id
            });
            if (eq?.owner_id) {
                notifications.push({
                    user_id: eq.owner_id,
                    title: "Booking Request Expired",
                    message: `A pending booking request for ${eq.name} expired without confirmation.`,
                    type: "booking",
                    related_booking_id: row.id
                });
            }
        }

        if (notifications.length > 0) {
            await supabaseAdmin.from("notifications").insert(notifications);
        }
    }

    return { expiredCount: rows.length };
};

const startBookingExpiryWorker = (intervalMs = DEFAULT_INTERVAL_MS) => {
    expireStalePendingBookingsOnce().catch((err) => {
        console.error("Initial booking expiry sweep error:", err.message);
    });

    const timer = setInterval(() => {
        expireStalePendingBookingsOnce().catch((err) => {
            console.error("Scheduled booking expiry sweep error:", err.message);
        });
    }, intervalMs);

    if (typeof timer.unref === "function") {
        timer.unref();
    }

    return timer;
};

module.exports = {
    expireStalePendingBookingsOnce,
    startBookingExpiryWorker
};
