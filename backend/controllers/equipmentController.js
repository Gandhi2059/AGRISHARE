const path = require("path");
const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const {
    isUuid,
    clean,
    cleanYear,
    cleanCoordinate,
    normalizeEquipmentRentalType,
    validateRentalPricing,
    escapePostgrestSearch,
    parseBooleanFlag
} = require("../utils/validation");

const EQUIPMENT_BUCKET = "equipment-images";

const resolvePublicImageUrl = (storagePath) => {
    if (!storagePath) return null;
    if (/^https?:\/\//i.test(storagePath)) return storagePath;
    const { data } = supabaseAdmin.storage
        .from(EQUIPMENT_BUCKET)
        .getPublicUrl(storagePath);
    return data?.publicUrl || null;
};

const enrichEquipmentRows = async (rows) => {
    if (!rows || rows.length === 0) return [];

    const equipmentIds = rows.map((row) => row.id);
    const ownerIds = [...new Set(rows.map((row) => row.owner_id))];

    const [imagesRes, reviewsRes, ownersRes] = await Promise.all([
        supabaseAdmin
            .from("equipment_images")
            .select("equipment_id, storage_path, is_primary, display_order")
            .in("equipment_id", equipmentIds)
            .order("is_primary", { ascending: false })
            .order("display_order", { ascending: true }),
        supabaseAdmin
            .from("reviews")
            .select("equipment_id, rating")
            .in("equipment_id", equipmentIds),
        supabaseAdmin
            .from("owner_public_profiles")
            .select("id, name, profile_image, is_verified")
            .in("id", ownerIds)
    ]);

    if (imagesRes.error) throw imagesRes.error;
    if (reviewsRes.error) throw reviewsRes.error;
    if (ownersRes.error) throw ownersRes.error;

    const imagesByEquipment = new Map();
    for (const img of imagesRes.data || []) {
        if (!imagesByEquipment.has(img.equipment_id)) {
            imagesByEquipment.set(img.equipment_id, []);
        }
        imagesByEquipment.get(img.equipment_id).push({
            ...img,
            public_url: resolvePublicImageUrl(img.storage_path)
        });
    }

    const reviewStatsByEquipment = new Map();
    for (const rev of reviewsRes.data || []) {
        const entry = reviewStatsByEquipment.get(rev.equipment_id) || {
            sum: 0,
            count: 0
        };
        entry.sum += Number(rev.rating || 0);
        entry.count += 1;
        reviewStatsByEquipment.set(rev.equipment_id, entry);
    }

    const ownersById = new Map();
    for (const owner of ownersRes.data || []) {
        ownersById.set(owner.id, owner);
    }

    return rows.map((item) => {
        const images = imagesByEquipment.get(item.id) || [];
        const primaryImage = images.find((i) => i.is_primary) || images[0] || null;
        const stats = reviewStatsByEquipment.get(item.id) || { sum: 0, count: 0 };
        const owner = ownersById.get(item.owner_id);

        return {
            ...item,
            status: item.is_available ? "available" : "unavailable",
            owner_name: owner?.name || "Equipment Owner",
            owner_is_verified: Boolean(owner?.is_verified),
            owner_profile_image: owner?.profile_image || null,
            image_url: primaryImage ? primaryImage.public_url : null,
            images,
            average_rating:
                stats.count === 0
                    ? 0
                    : Number((stats.sum / stats.count).toFixed(2)),
            review_count: stats.count
        };
    });
};

const uploadEquipmentImage = async (ownerId, equipmentId, file) => {
    const ext = path.extname(file.originalname || "").toLowerCase() || ".jpg";
    const storagePath = `${ownerId}/${equipmentId}/photo-${Date.now()}${ext}`;

    const { error: uploadError } = await supabaseAdmin.storage
        .from(EQUIPMENT_BUCKET)
        .upload(storagePath, file.buffer, {
            contentType: file.mimetype || "image/jpeg",
            upsert: false
        });

    if (uploadError) {
        throw uploadError;
    }

    return storagePath;
};

const validateEquipmentPayload = (body, { isUpdate = false } = {}) => {
    const name = clean(body.name);
    const type = clean(body.type);

    if (!name || !type) {
        return { error: "Name and category are required" };
    }

    const rentalType = normalizeEquipmentRentalType(body.rental_type);
    if (!rentalType) {
        return {
            error: "Rental type must be hourly, daily, or both"
        };
    }

    const pricing = validateRentalPricing(
        rentalType,
        body.price_per_hour,
        body.price_per_day
    );
    if (pricing.error) {
        return { error: pricing.error };
    }

    const manufacturingYear = cleanYear(body.manufacturing_year);
    const purchaseYear = cleanYear(body.purchase_year);

    if (manufacturingYear === undefined || purchaseYear === undefined) {
        return {
            error: "Please enter valid manufacturing and purchase years"
        };
    }

    if (
        manufacturingYear !== null &&
        purchaseYear !== null &&
        purchaseYear < manufacturingYear
    ) {
        return {
            error: "Purchase year cannot be before manufacturing year"
        };
    }

    const latitude = cleanCoordinate(body.latitude, -90, 90);
    const longitude = cleanCoordinate(body.longitude, -180, 180);

    if (latitude === undefined || longitude === undefined) {
        return { error: "Invalid GPS coordinates" };
    }

    const availabilityInput =
        body.is_available !== undefined ? body.is_available : body.status;
    const isAvailable = parseBooleanFlag(availabilityInput, true);

    if (isUpdate && availabilityInput !== undefined && isAvailable === null) {
        return { error: "Invalid equipment status" };
    }

    return {
        data: {
            name,
            type,
            brand: clean(body.brand),
            model: clean(body.model),
            number_plate: clean(body.number_plate),
            manufacturing_year: manufacturingYear,
            purchase_year: purchaseYear,
            equipment_condition: clean(body.equipment_condition),
            usage_duration: clean(body.usage_duration),
            purpose: clean(body.purpose),
            description: clean(body.description),
            rental_type: rentalType,
            price_per_hour: pricing.pricePerHour,
            price_per_day: pricing.pricePerDay,
            location: clean(body.location),
            province: clean(body.province),
            district: clean(body.district),
            municipality: clean(body.municipality),
            latitude,
            longitude,
            is_available: isAvailable === null ? true : isAvailable
        }
    };
};

// =============================================================================
// GET ALL APPROVED & AVAILABLE EQUIPMENT (PUBLIC)
// =============================================================================
const getEquipment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const {
            search = "",
            type = "",
            status = "",
            province = "",
            district = "",
            municipality = ""
        } = req.query;

        let query = supabaseAdmin
            .from("equipment")
            .select("*")
            .eq("listing_status", "approved")
            .order("created_at", { ascending: false });

        if (status && String(status).trim() !== "") {
            const parsedStatus = parseBooleanFlag(status, null);
            if (parsedStatus !== null) {
                query = query.eq("is_available", parsedStatus);
            }
        } else {
            query = query.eq("is_available", true);
        }

        if (type && String(type).trim() !== "") {
            query = query.eq("type", String(type).trim());
        }
        if (province && String(province).trim() !== "") {
            query = query.eq("province", String(province).trim());
        }
        if (district && String(district).trim() !== "") {
            query = query.eq("district", String(district).trim());
        }
        if (municipality && String(municipality).trim() !== "") {
            query = query.eq("municipality", String(municipality).trim());
        }

        const safeSearch = escapePostgrestSearch(search);
        if (safeSearch) {
            query = query.or(
                `name.ilike.%${safeSearch}%,type.ilike.%${safeSearch}%,location.ilike.%${safeSearch}%,district.ilike.%${safeSearch}%,municipality.ilike.%${safeSearch}%`
            );
        }

        const { data, error } = await query;
        if (error) throw error;

        const enriched = await enrichEquipmentRows(data);
        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GET SINGLE EQUIPMENT
// =============================================================================
const getEquipmentById = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data, error } = await supabaseAdmin
            .from("equipment")
            .select("*")
            .eq("id", id)
            .single();

        if (error || !data) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        const isPubliclyVisible =
            data.listing_status === "approved" && data.is_available === true;
        const isOwnerOrAdmin =
            req.user &&
            (req.user.role === "admin" || data.owner_id === req.user.id);

        if (!isPubliclyVisible && !isOwnerOrAdmin) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        const [enriched] = await enrichEquipmentRows([data]);
        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GET OWNER'S EQUIPMENT
// =============================================================================
const getMyEquipment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("equipment")
            .select("*")
            .eq("owner_id", req.user.id)
            .order("created_at", { ascending: false });

        if (error) throw error;

        const enriched = await enrichEquipmentRows(data);
        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// CREATE EQUIPMENT - OWNER / ADMIN
// =============================================================================
const createEquipment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const validation = validateEquipmentPayload(req.body);
        if (validation.error) {
            return res.status(400).json({ message: validation.error });
        }

        const insertPayload = {
            ...validation.data,
            owner_id: req.user.id,
            listing_status: req.user.role === "admin" ? "approved" : "pending"
        };

        const { data: created, error: insertError } = await supabaseAdmin
            .from("equipment")
            .insert(insertPayload)
            .select("*")
            .single();

        if (insertError) throw insertError;

        let imagePath = clean(req.body.image_path);
        if (req.file) {
            imagePath = await uploadEquipmentImage(req.user.id, created.id, req.file);
        }

        if (imagePath) {
            const { error: imgError } = await supabaseAdmin
                .from("equipment_images")
                .insert({
                    equipment_id: created.id,
                    storage_path: imagePath,
                    is_primary: true,
                    display_order: 0
                });

            if (imgError) throw imgError;
        }

        const [enriched] = await enrichEquipmentRows([created]);

        return res.status(201).json({
            message: "Equipment added successfully",
            equipmentId: created.id,
            equipment: enriched
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// UPDATE EQUIPMENT - OWNER (OWN) / ADMIN
// =============================================================================
const updateEquipment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data: existing, error: fetchError } = await supabaseAdmin
            .from("equipment")
            .select("*")
            .eq("id", id)
            .single();

        if (fetchError || !existing) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && existing.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only edit your own equipment"
            });
        }

        const validation = validateEquipmentPayload(req.body, { isUpdate: true });
        if (validation.error) {
            return res.status(400).json({ message: validation.error });
        }

        const { data: updated, error: updateError } = await supabaseAdmin
            .from("equipment")
            .update(validation.data)
            .eq("id", id)
            .select("*")
            .single();

        if (updateError) throw updateError;

        let newImagePath = clean(req.body.image_path);
        if (req.file) {
            newImagePath = await uploadEquipmentImage(existing.owner_id, id, req.file);
        }

        if (newImagePath) {
            await supabaseAdmin
                .from("equipment_images")
                .update({ is_primary: false })
                .eq("equipment_id", id)
                .eq("is_primary", true);

            const { error: imgError } = await supabaseAdmin
                .from("equipment_images")
                .insert({
                    equipment_id: id,
                    storage_path: newImagePath,
                    is_primary: true,
                    display_order: 0
                });

            if (imgError) throw imgError;
        }

        const [enriched] = await enrichEquipmentRows([updated]);

        return res.json({
            message: "Equipment updated successfully",
            equipment: enriched
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// DELETE EQUIPMENT - OWNER (OWN) / ADMIN
// =============================================================================
const deleteEquipment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data: existing, error: fetchError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", id)
            .single();

        if (fetchError || !existing) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && existing.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only delete your own equipment"
            });
        }

        const { data: images } = await supabaseAdmin
            .from("equipment_images")
            .select("storage_path")
            .eq("equipment_id", id);

        const { error: deleteError } = await supabaseAdmin
            .from("equipment")
            .delete()
            .eq("id", id);

        if (deleteError) throw deleteError;

        const storagePaths = (images || [])
            .map((img) => img.storage_path)
            .filter((p) => p && !/^https?:\/\//i.test(p));

        if (storagePaths.length > 0) {
            await supabaseAdmin.storage.from(EQUIPMENT_BUCKET).remove(storagePaths);
        }

        return res.json({
            message: "Equipment deleted successfully"
        });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getEquipment,
    getEquipmentById,
    getMyEquipment,
    createEquipment,
    updateEquipment,
    deleteEquipment,
    validateEquipmentPayload
};
