const express = require("express");
const multer = require("multer");
const path = require("path");

const { authenticate } = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const controller = require("../controllers/verificationController");

const router = express.Router();

const ALLOWED_MIMES = new Set([
    "image/jpeg",
    "image/png",
    "image/webp",
    "application/pdf"
]);
const ALLOWED_EXTS = new Set([".jpg", ".jpeg", ".png", ".webp", ".pdf"]);

const upload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 10 * 1024 * 1024 },
    fileFilter: (req, file, cb) => {
        const ext = path.extname(file.originalname || "").toLowerCase();
        if (!ALLOWED_MIMES.has(file.mimetype) || !ALLOWED_EXTS.has(ext)) {
            const err = new Error("Only JPEG, PNG, WebP, or PDF documents are allowed");
            err.statusCode = 400;
            return cb(err);
        }
        return cb(null, true);
    }
});

router.use(authenticate, authorize("owner", "admin"));
router.post("/", upload.single("document"), controller.submitVerification);
router.get("/my", controller.getMyVerifications);

module.exports = router;
