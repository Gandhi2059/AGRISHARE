const crypto = require("crypto");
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
const { detectAllowedImageType } = require("../utils/fileSignature");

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
            .select("id, equipment_id, storage_path, is_primary, display_order")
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
    const detected = detectAllowedImageType(file.buffer);
    if (!detected) {
        const err = new Error(
            "Invalid image file signature. Upload a valid JPEG, PNG, or WebP image."
        );
        err.statusCode = 400;
        throw err;
    }

    const storagePath = `${ownerId}/${equipmentId}/photo-${Date.now()}-${crypto.randomUUID().slice(0, 8)}${detected.ext}`;

    const { error: uploadError } = await supabaseAdmin.storage
        .from(EQUIPMENT_BUCKET)
        .upload(storagePath, file.buffer, {
            contentType: detected.mime,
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
            municipality = "",
            min_price = "",
            max_price = "",
            sort = "newest"
        } = req.query;

        let query = supabaseAdmin
            .from("equipment")
            .select("*")
            .eq("listing_status", "approved");

        const normalizedSort = String(sort || "newest").trim().toLowerCase();
        if (normalizedSort === "price_low") {
            query = query
                .order("price_per_day", { ascending: true })
                .order("price_per_hour", { ascending: true });
        } else if (normalizedSort === "price_high") {
            query = query
                .order("price_per_day", { ascending: false })
                .order("price_per_hour", { ascending: false });
        } else if (normalizedSort === "name") {
            query = query.order("name", { ascending: true });
        } else {
            query = query.order("created_at", { ascending: false });
        }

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

        // Apply price range against the listing's effective rental rate
        // (supports daily-only, hourly-only, and both cleanly).
        const parsedMin = min_price !== "" && min_price !== undefined ? Number(min_price) : null;
        const parsedMax = max_price !== "" && max_price !== undefined ? Number(max_price) : null;
        let filteredRows = data || [];

        if (parsedMin !== null && Number.isFinite(parsedMin) && parsedMin >= 0) {
            filteredRows = filteredRows.filter((item) => {
                const effective = Number(item.price_per_day) > 0
                    ? Number(item.price_per_day)
                    : Number(item.price_per_hour || 0);
                return effective >= parsedMin;
            });
        }
        if (parsedMax !== null && Number.isFinite(parsedMax) && parsedMax >= 0) {
            filteredRows = filteredRows.filter((item) => {
                const effective = Number(item.price_per_day) > 0
                    ? Number(item.price_per_day)
                    : Number(item.price_per_hour || 0);
                return effective <= parsedMax;
            });
        }

        const enriched = await enrichEquipmentRows(filteredRows);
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
        let uploadedPath = null;
        if (imagePath && !/^https?:\/\//i.test(imagePath)) {
            if (imagePath.includes("..") || !imagePath.startsWith(`${req.user.id}/`)) {
                await supabaseAdmin.from("equipment").delete().eq("id", created.id);
                return res.status(403).json({
                    message: "Image path must belong to your own storage folder"
                });
            }
        }
        if (req.file) {
            try {
                imagePath = await uploadEquipmentImage(req.user.id, created.id, req.file);
                uploadedPath = imagePath;
            } catch (uploadErr) {
                await supabaseAdmin.from("equipment").delete().eq("id", created.id);
                throw uploadErr;
            }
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

            if (imgError) {
                if (uploadedPath) {
                    await supabaseAdmin.storage.from(EQUIPMENT_BUCKET).remove([uploadedPath]);
                }
                throw imgError;
            }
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
        let uploadedNewPath = null;
        if (newImagePath && !/^https?:\/\//i.test(newImagePath)) {
            if (newImagePath.includes("..") || !newImagePath.startsWith(`${existing.owner_id}/`)) {
                return res.status(403).json({
                    message: "Image path must belong to the equipment owner's storage folder"
                });
            }
        }
        if (req.file) {
            newImagePath = await uploadEquipmentImage(existing.owner_id, id, req.file);
            uploadedNewPath = newImagePath;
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

            if (imgError) {
                if (uploadedNewPath) {
                    await supabaseAdmin.storage.from(EQUIPMENT_BUCKET).remove([uploadedNewPath]);
                }
                throw imgError;
            }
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

// =============================================================================
// EQUIPMENT AVAILABILITY & BLACKOUT WINDOWS
// =============================================================================
const getEquipmentAvailability = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const [blackoutsRes, bookedRes] = await Promise.all([
            supabaseAdmin
                .from("equipment_availability")
                .select("id, equipment_id, start_at, end_at, is_available, reason, created_at")
                .eq("equipment_id", id)
                .order("start_at", { ascending: true }),
            supabaseAdmin
                .from("bookings")
                .select("id, start_at, end_at, status")
                .eq("equipment_id", id)
                .in("status", ["pending", "confirmed"])
                .order("start_at", { ascending: true })
        ]);

        if (blackoutsRes.error) throw blackoutsRes.error;
        if (bookedRes.error) throw bookedRes.error;

        return res.json({
            equipment_id: id,
            blackout_windows: blackoutsRes.data || [],
            active_bookings: bookedRes.data || []
        });
    } catch (error) {
        return next(error);
    }
};

const addEquipmentBlackout = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data: eq, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", id)
            .single();

        if (eqError || !eq) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && eq.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only manage availability for your own equipment"
            });
        }

        const start = new Date(req.body?.start_at);
        const end = new Date(req.body?.end_at);
        if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime()) || end <= start) {
            return res.status(400).json({
                message: "Valid start_at and end_at (with end after start) are required"
            });
        }

        const { data: created, error } = await supabaseAdmin
            .from("equipment_availability")
            .insert({
                equipment_id: id,
                start_at: start.toISOString(),
                end_at: end.toISOString(),
                is_available: false,
                reason: clean(req.body?.reason)
            })
            .select("*")
            .single();

        if (error) throw error;

        return res.status(201).json({
            message: "Availability blackout added",
            blackout: created
        });
    } catch (error) {
        return next(error);
    }
};

const deleteEquipmentBlackout = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id, blackoutId } = req.params;
        if (!isUuid(id) || !isUuid(blackoutId)) {
            return res.status(400).json({ message: "Invalid ID" });
        }

        const { data: eq, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", id)
            .single();

        if (eqError || !eq) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && eq.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only manage availability for your own equipment"
            });
        }

        const { error } = await supabaseAdmin
            .from("equipment_availability")
            .delete()
            .eq("id", blackoutId)
            .eq("equipment_id", id);

        if (error) throw error;
        return res.json({ message: "Availability blackout removed" });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GET AVAILABLE FILTER LOCATIONS FROM APPROVED EQUIPMENT (PUBLIC)
// =============================================================================
const getEquipmentLocations = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("equipment")
            .select("province, district, municipality, type")
            .eq("listing_status", "approved")
            .eq("is_available", true);

        if (error) throw error;

        const uniqSorted = (vals) =>
            [...new Set(vals.map((v) => (typeof v === "string" ? v.trim() : "")).filter(Boolean))].sort(
                (a, b) => a.localeCompare(b)
            );

        const rows = data || [];
        return res.json({
            provinces: uniqSorted(rows.map((r) => r.province)),
            districts: uniqSorted(rows.map((r) => r.district)),
            municipalities: uniqSorted(rows.map((r) => r.municipality)),
            categories: uniqSorted(rows.map((r) => r.type))
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// EQUIPMENT IMAGE GALLERY MANAGEMENT (OWNER / ADMIN)
// =============================================================================
const MAX_IMAGES_PER_EQUIPMENT = 8;

const addEquipmentImage = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id } = req.params;
        if (!isUuid(id)) {
            return res.status(400).json({ message: "Invalid equipment ID" });
        }

        const { data: eq, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", id)
            .single();

        if (eqError || !eq) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && eq.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only manage images for your own equipment"
            });
        }

        const { data: existingImages, error: listErr } = await supabaseAdmin
            .from("equipment_images")
            .select("id, is_primary, display_order")
            .eq("equipment_id", id)
            .order("display_order", { ascending: true });

        if (listErr) throw listErr;

        if ((existingImages || []).length >= MAX_IMAGES_PER_EQUIPMENT) {
            return res.status(400).json({
                message: `Maximum of ${MAX_IMAGES_PER_EQUIPMENT} images allowed per listing`
            });
        }

        let storagePath = clean(req.body?.image_path);
        let uploadedPath = null;

        if (req.file) {
            storagePath = await uploadEquipmentImage(eq.owner_id, id, req.file);
            uploadedPath = storagePath;
        } else if (storagePath && !/^https?:\/\//i.test(storagePath)) {
            if (storagePath.includes("..") || !storagePath.startsWith(`${eq.owner_id}/`)) {
                return res.status(403).json({
                    message: "Image path must belong to the equipment owner's storage folder"
                });
            }
        }

        if (!storagePath) {
            return res.status(400).json({ message: "An image file or image_path is required" });
        }

        const hasPrimary = (existingImages || []).some((img) => img.is_primary);
        const maxOrder = (existingImages || []).reduce(
            (max, img) => Math.max(max, Number(img.display_order || 0)),
            -1
        );

        const { data: created, error: insertErr } = await supabaseAdmin
            .from("equipment_images")
            .insert({
                equipment_id: id,
                storage_path: storagePath,
                is_primary: !hasPrimary,
                display_order: maxOrder + 1
            })
            .select("id, equipment_id, storage_path, is_primary, display_order, created_at")
            .single();

        if (insertErr) {
            if (uploadedPath) {
                await supabaseAdmin.storage.from(EQUIPMENT_BUCKET).remove([uploadedPath]);
            }
            throw insertErr;
        }

        return res.status(201).json({
            message: "Image added successfully",
            image: {
                ...created,
                public_url: resolvePublicImageUrl(created.storage_path)
            }
        });
    } catch (error) {
        return next(error);
    }
};

const deleteEquipmentImage = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { id, imageId } = req.params;
        if (!isUuid(id) || !isUuid(imageId)) {
            return res.status(400).json({ message: "Invalid ID" });
        }

        const { data: eq, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, owner_id")
            .eq("id", id)
            .single();

        if (eqError || !eq) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        if (req.user.role !== "admin" && eq.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only delete images for your own equipment"
            });
        }

        const { data: target, error: findErr } = await supabaseAdmin
            .from("equipment_images")
            .select("id, storage_path, is_primary")
            .eq("id", imageId)
            .eq("equipment_id", id)
            .maybeSingle();

        if (findErr) throw findErr;
        if (!target) {
            return res.status(404).json({ message: "Image not found" });
        }

        const { error: delErr } = await supabaseAdmin
            .from("equipment_images")
            .delete()
            .eq("id", imageId)
            .eq("equipment_id", id);

        if (delErr) throw delErr;

        if (target.storage_path && !/^https?:\/\//i.test(target.storage_path)) {
            await supabaseAdmin.storage.from(EQUIPMENT_BUCKET).remove([target.storage_path]);
        }

        if (target.is_primary) {
            const { data: nextImg } = await supabaseAdmin
                .from("equipment_images")
                .select("id")
                .eq("equipment_id", id)
                .order("display_order", { ascending: true })
                .limit(1)
                .maybeSingle();

            if (nextImg?.id) {
                await supabaseAdmin
                    .from("equipment_images")
                    .update({ is_primary: true })
                    .eq("id", nextImg.id);
            }
        }

        return res.json({ message: "Image deleted successfully" });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getEquipment,
    getEquipmentLocations,
    getEquipmentById,
    getMyEquipment,
    createEquipment,
    updateEquipment,
    deleteEquipment,
    addEquipmentImage,
    deleteEquipmentImage,
    getEquipmentAvailability,
    addEquipmentBlackout,
    deleteEquipmentBlackout,
    validateEquipmentPayload
};
