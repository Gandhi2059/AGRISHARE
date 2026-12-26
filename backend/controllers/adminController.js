const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

const writeAuditLog = async ({ actorId, action, entityType, entityId, metadata = {} }) => {
    const { error } = await supabaseAdmin.from("audit_logs").insert({
        actor_id: actorId,
        action,
        entity_type: entityType,
        entity_id: entityId || null,
        metadata
    });

    if (error) {
        console.error("Audit log insert failed:", error.message);
    }
};

const getDashboard = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const [
            farmersRes,
            ownersRes,
            pendingEquipmentRes,
            approvedEquipmentRes,
            bookingsRes,
            completedPaymentsRes,
            openComplaintsRes
        ] = await Promise.all([
            supabaseAdmin
                .from("profiles")
                .select("id", { count: "exact", head: true })
                .eq("role", "farmer"),
            supabaseAdmin
                .from("profiles")
                .select("id", { count: "exact", head: true })
                .eq("role", "owner"),
            supabaseAdmin
                .from("equipment")
                .select("id", { count: "exact", head: true })
                .eq("listing_status", "pending"),
            supabaseAdmin
                .from("equipment")
                .select("id", { count: "exact", head: true })
                .eq("listing_status", "approved"),
            supabaseAdmin
                .from("bookings")
                .select("id", { count: "exact", head: true }),
            supabaseAdmin
                .from("payments")
                .select("amount")
                .eq("status", "completed"),
            supabaseAdmin
                .from("complaints")
                .select("id", { count: "exact", head: true })
                .in("status", ["open", "in_review"])
        ]);

        for (const r of [
            farmersRes,
            ownersRes,
            pendingEquipmentRes,
            approvedEquipmentRes,
            bookingsRes,
            completedPaymentsRes,
            openComplaintsRes
        ]) {
            if (r.error) throw r.error;
        }

        const totalRevenue = (completedPaymentsRes.data || []).reduce(
            (sum, p) => sum + Number(p.amount || 0),
            0
        );

        return res.json({
            totalFarmers: farmersRes.count || 0,
            totalOwners: ownersRes.count || 0,
            pendingEquipment: pendingEquipmentRes.count || 0,
            approvedEquipment: approvedEquipmentRes.count || 0,
            totalBookings: bookingsRes.count || 0,
            totalVerifiedRevenue: Number(totalRevenue.toFixed(2)),
            openComplaints: openComplaintsRes.count || 0
        });
    } catch (error) {
        return next(error);
    }
};

const getUsers = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        let query = supabaseAdmin
            .from("profiles")
            .select("id, name, email, phone, role, status, is_verified, created_at")
            .order("created_at", { ascending: false });

        if (req.query.role) {
            query = query.eq("role", String(req.query.role).trim());
        }
        if (req.query.status) {
            query = query.eq("status", String(req.query.status).trim());
        }

        const { data, error } = await query;
        if (error) throw error;

        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const updateUserStatus = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid user ID" });
        }

        if (id === req.user.id) {
            return res.status(400).json({ message: "You cannot change your own status" });
        }

        const { status, is_verified } = req.body;
        const updates = {};

        if (status !== undefined) {
            if (!["active", "suspended", "pending"].includes(status)) {
                return res.status(400).json({ message: "Invalid account status" });
            }
            updates.status = status;
        }

        if (typeof is_verified === "boolean") {
            updates.is_verified = is_verified;
        }

        if (Object.keys(updates).length === 0) {
            return res.status(400).json({ message: "No valid user updates provided" });
        }

        const { data, error } = await supabaseAdmin
            .from("profiles")
            .update(updates)
            .eq("id", id)
            .select("id, name, email, role, status, is_verified")
            .single();

        if (error || !data) {
            return res.status(404).json({ message: "User not found" });
        }

        await writeAuditLog({
            actorId: req.user.id,
            action: "admin.user.status_updated",
            entityType: "profiles",
            entityId: id,
            metadata: updates
        });

        return res.json({ message: "User updated successfully", user: data });
    } catch (error) {
        return next(error);
    }
};

const getAllEquipment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        let query = supabaseAdmin
            .from("equipment")
            .select("*")
            .order("created_at", { ascending: false });

        if (req.query.listing_status) {
            query = query.eq("listing_status", String(req.query.listing_status).trim());
        }

        const { data, error } = await query;
        if (error) throw error;

        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const moderateEquipment = async (req, res, next, targetStatus) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const rejectionReason = clean(req.body?.reason);
        if (targetStatus === "rejected" && !rejectionReason) {
            return res.status(400).json({
                message: "Rejection reason is required"
            });
        }

        const updates = {
            listing_status: targetStatus,
            approved_by: req.user.id,
            approved_at: new Date().toISOString(),
            rejection_reason: targetStatus === "rejected" ? rejectionReason : null
        };

        const { data: updated, error } = await supabaseAdmin
            .from("equipment")
            .update(updates)
            .eq("id", id)
            .select("*")
            .single();

        if (error || !updated) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        await supabaseAdmin.from("notifications").insert({
            user_id: updated.owner_id,
            title:
                targetStatus === "approved"
                    ? "Equipment Approved"
                    : "Equipment Listing Rejected",
            message:
                targetStatus === "approved"
                    ? `Your equipment "${updated.name}" has been approved and is now visible to farmers.`
                    : `Your equipment "${updated.name}" was rejected: ${rejectionReason}`,
            type: "moderation"
        });

        await writeAuditLog({
            actorId: req.user.id,
            action: `admin.equipment.${targetStatus}`,
            entityType: "equipment",
            entityId: id,
            metadata: { rejection_reason: rejectionReason }
        });

        return res.json({
            message: `Equipment ${targetStatus} successfully`,
            equipment: updated
        });
    } catch (error) {
        return next(error);
    }
};

const approveEquipment = (req, res, next) =>
    moderateEquipment(req, res, next, "approved");

const rejectEquipment = (req, res, next) =>
    moderateEquipment(req, res, next, "rejected");

const getAllBookings = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        let query = supabaseAdmin
            .from("bookings")
            .select("*")
            .order("created_at", { ascending: false });

        if (req.query.status) {
            query = query.eq("status", String(req.query.status).trim());
        }

        const { data, error } = await query;
        if (error) throw error;

        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const getAllPayments = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("payments")
            .select("*")
            .order("created_at", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const getReports = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const [complaintsRes, verificationsRes] = await Promise.all([
            supabaseAdmin
                .from("complaints")
                .select("*")
                .order("created_at", { ascending: false }),
            supabaseAdmin
                .from("user_verifications")
                .select("*")
                .order("created_at", { ascending: false })
        ]);

        if (complaintsRes.error) throw complaintsRes.error;
        if (verificationsRes.error) throw verificationsRes.error;

        return res.json({
            complaints: complaintsRes.data || [],
            verifications: verificationsRes.data || []
        });
    } catch (error) {
        return next(error);
    }
};

const updateReportStatus = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid complaint ID" });
        }

        const { status, resolution_notes } = req.body;
        if (!["open", "in_review", "resolved", "dismissed"].includes(status)) {
            return res.status(400).json({ message: "Invalid complaint status" });
        }

        const updates = {
            status,
            resolution_notes: clean(resolution_notes),
            resolved_by: ["resolved", "dismissed"].includes(status) ? req.user.id : null,
            resolved_at: ["resolved", "dismissed"].includes(status)
                ? new Date().toISOString()
                : null
        };

        const { data, error } = await supabaseAdmin
            .from("complaints")
            .update(updates)
            .eq("id", id)
            .select("*")
            .single();

        if (error || !data) {
            return res.status(404).json({ message: "Complaint not found" });
        }

        await writeAuditLog({
            actorId: req.user.id,
            action: "admin.complaint.updated",
            entityType: "complaints",
            entityId: id,
            metadata: { status }
        });

        return res.json({ message: "Complaint updated successfully", complaint: data });
    } catch (error) {
        return next(error);
    }
};

const getReviews = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("reviews")
            .select("*")
            .order("created_at", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const deleteReview = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid review ID" });
        }

        const { data: deleted, error } = await supabaseAdmin
            .from("reviews")
            .delete()
            .eq("id", id)
            .select("id, equipment_id, farmer_id")
            .maybeSingle();

        if (error) throw error;
        if (!deleted) {
            return res.status(404).json({ message: "Review not found" });
        }

        await writeAuditLog({
            actorId: req.user.id,
            action: "admin.review.deleted",
            entityType: "reviews",
            entityId: id,
            metadata: { equipment_id: deleted.equipment_id }
        });

        return res.json({ message: "Review removed successfully" });
    } catch (error) {
        return next(error);
    }
};

const updateVerificationStatus = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid verification ID" });
        }

        const { status, reviewer_notes } = req.body;
        if (!["approved", "rejected"].includes(status)) {
            return res.status(400).json({
                message: "Status must be approved or rejected"
            });
        }

        const updates = {
            status,
            reviewer_notes: clean(reviewer_notes),
            reviewed_by: req.user.id,
            reviewed_at: new Date().toISOString()
        };

        const { data: updated, error } = await supabaseAdmin
            .from("user_verifications")
            .update(updates)
            .eq("id", id)
            .select("*")
            .maybeSingle();

        if (error) throw error;
        if (!updated) {
            return res.status(404).json({ message: "Verification record not found" });
        }

        if (status === "approved") {
            await supabaseAdmin
                .from("profiles")
                .update({ is_verified: true })
                .eq("id", updated.user_id);
        }

        await supabaseAdmin.from("notifications").insert({
            user_id: updated.user_id,
            title:
                status === "approved"
                    ? "Verification Approved"
                    : "Verification Rejected",
            message:
                status === "approved"
                    ? `Your ${updated.document_type} verification has been approved.`
                    : `Your ${updated.document_type} verification was rejected: ${updates.reviewer_notes || "Please resubmit clearer documents."}`,
            type: "verification"
        });

        await writeAuditLog({
            actorId: req.user.id,
            action: `admin.verification.${status}`,
            entityType: "user_verifications",
            entityId: id,
            metadata: { user_id: updated.user_id }
        });

        return res.json({
            message: `Verification ${status} successfully`,
            verification: updated
        });
    } catch (error) {
        return next(error);
    }
};

const getVerificationDocumentUrl = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid verification ID" });
        }

        const { data: verification, error } = await supabaseAdmin
            .from("user_verifications")
            .select("id, document_path")
            .eq("id", id)
            .maybeSingle();

        if (error) throw error;
        if (!verification) {
            return res.status(404).json({ message: "Verification record not found" });
        }

        const { data: signed, error: signErr } = await supabaseAdmin.storage
            .from("verification-documents")
            .createSignedUrl(verification.document_path, 300);

        if (signErr) throw signErr;

        return res.json({
            url: signed?.signedUrl || null,
            expiresIn: 300
        });
    } catch (error) {
        return next(error);
    }
};

const getAuditLogs = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const limit = Math.min(200, Math.max(1, Number(req.query.limit) || 100));
        const { data, error } = await supabaseAdmin
            .from("audit_logs")
            .select("*")
            .order("created_at", { ascending: false })
            .limit(limit);

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getDashboard,
    getUsers,
    updateUserStatus,
    getAllEquipment,
    approveEquipment,
    rejectEquipment,
    getAllBookings,
    getAllPayments,
    getReviews,
    deleteReview,
    getReports,
    updateReportStatus,
    updateVerificationStatus,
    getVerificationDocumentUrl,
    getAuditLogs
};
