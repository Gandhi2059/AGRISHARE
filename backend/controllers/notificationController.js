const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid } = require("../utils/validation");

const getNotifications = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("notifications")
            .select("*")
            .eq("user_id", req.user.id)
            .order("created_at", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const getUnreadNotifications = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("notifications")
            .select("*")
            .eq("user_id", req.user.id)
            .eq("is_read", false)
            .order("created_at", { ascending: true });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const markNotificationRead = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid notification ID" });
        }

        const { data, error } = await supabaseAdmin
            .from("notifications")
            .update({ is_read: true })
            .eq("id", id)
            .eq("user_id", req.user.id)
            .select("id");

        if (error) throw error;
        if (!data || data.length === 0) {
            return res.status(404).json({ message: "Notification not found" });
        }

        return res.json({ message: "Notification marked as read" });
    } catch (error) {
        return next(error);
    }
};

const markAllRead = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { error } = await supabaseAdmin
            .from("notifications")
            .update({ is_read: true })
            .eq("user_id", req.user.id)
            .eq("is_read", false);

        if (error) throw error;
        return res.json({ message: "Notifications marked as read" });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getNotifications,
    getUnreadNotifications,
    markNotificationRead,
    markAllRead
};
