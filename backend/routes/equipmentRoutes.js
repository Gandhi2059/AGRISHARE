const express = require("express");
const multer = require("multer");
const path = require("path");

const {
    authenticate,
    optionalAuthenticate
} = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/equipmentController");

const router = express.Router();

const ALLOWED_MIME_TYPES = new Set([
    "image/jpeg",
    "image/png",
    "image/webp"
]);
const ALLOWED_EXTENSIONS = new Set([".jpg", ".jpeg", ".png", ".webp"]);

const upload = multer({
    storage: multer.memoryStorage(),
    limits: {
        fileSize: 5 * 1024 * 1024 // 5 MB limit matching Supabase Storage bucket
    },
    fileFilter: (req, file, cb) => {
        const ext = path.extname(file.originalname || "").toLowerCase();
        if (!ALLOWED_MIME_TYPES.has(file.mimetype) || !ALLOWED_EXTENSIONS.has(ext)) {
            const err = new Error("Only JPEG, PNG, and WebP images are allowed");
            err.statusCode = 400;
            return cb(err);
        }
        return cb(null, true);
    }
});

router.get("/", controller.getEquipment);

router.get(
    "/owner/mine",
    authenticate,
    authorize("owner", "admin"),
    controller.getMyEquipment
);

router.get("/:id", optionalAuthenticate, controller.getEquipmentById);

router.post(
    "/",
    authenticate,
    authorize("owner", "admin"),
    upload.single("image"),
    controller.createEquipment
);

router.put(
    "/:id",
    authenticate,
    authorize("owner", "admin"),
    upload.single("image"),
    controller.updateEquipment
);

router.delete(
    "/:id",
    authenticate,
    authorize("owner", "admin"),
    controller.deleteEquipment
);

module.exports = router;
