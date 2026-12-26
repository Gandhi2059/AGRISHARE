const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

const getEquipmentMaintenance = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { equipmentId } = req.params;
        if (!isUuid(equipmentId)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data: eq, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", equipmentId)
            .single();

        if (eqError || !eq) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && eq.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only view maintenance records for your own equipment"
            });
        }

        const { data, error } = await supabaseAdmin
            .from("maintenance_records")
            .select("*")
            .eq("equipment_id", equipmentId)
            .order("maintenance_date", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

const createMaintenanceRecord = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { equipment_id, description, cost, maintenance_date, next_service_date } =
            req.body;

        if (!isUuid(equipment_id)) {
            return res.status(400).json({ message: "Valid equipment_id is required" });
        }

        const cleanDesc = clean(description);
        if (!cleanDesc || cleanDesc.length < 3) {
            return res.status(400).json({ message: "Maintenance description is required" });
        }

        const dateStr = clean(maintenance_date);
        if (!dateStr || !/^\d{4}-\d{2}-\d{2}$/.test(dateStr)) {
            return res.status(400).json({
                message: "Valid maintenance_date (YYYY-MM-DD) is required"
            });
        }

        const nextDateStr = clean(next_service_date);
        if (nextDateStr && !/^\d{4}-\d{2}-\d{2}$/.test(nextDateStr)) {
            return res.status(400).json({
                message: "next_service_date must be YYYY-MM-DD"
            });
        }

        let costValue = null;
        if (cost !== undefined && cost !== null && String(cost).trim() !== "") {
            const parsed = Number(cost);
            if (!Number.isFinite(parsed) || parsed < 0) {
                return res.status(400).json({ message: "Cost must be a non-negative number" });
            }
            costValue = parsed;
        }

        const { data: eq, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", equipment_id)
            .single();

        if (eqError || !eq) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && eq.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only add maintenance records for your own equipment"
            });
        }

        const { data: record, error } = await supabaseAdmin
            .from("maintenance_records")
            .insert({
                equipment_id,
                owner_id: eq.owner_id,
                description: cleanDesc,
                cost: costValue,
                maintenance_date: dateStr,
                next_service_date: nextDateStr
            })
            .select("*")
            .single();

        if (error) throw error;

        return res.status(201).json({
            message: "Maintenance record added",
            record
        });
    } catch (error) {
        return next(error);
    }
};

const deleteMaintenanceRecord = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid maintenance record ID" });
        }

        const { data: existing, error: fetchError } = await supabaseAdmin
            .from("maintenance_records")
            .select("id, owner_id")
            .eq("id", id)
            .single();

        if (fetchError || !existing) {
            return res.status(404).json({ message: "Maintenance record not found" });
        }

        if (req.user.role !== "admin" && existing.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only delete your own maintenance records"
            });
        }

        const { error } = await supabaseAdmin
            .from("maintenance_records")
            .delete()
            .eq("id", id);

        if (error) throw error;
        return res.json({ message: "Maintenance record deleted" });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getEquipmentMaintenance,
    createMaintenanceRecord,
    deleteMaintenanceRecord
};
