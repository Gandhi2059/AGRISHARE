const express = require("express");
const cors = require("cors");
const multer = require("multer");

require("dotenv").config();

const { supabaseAdmin, ensureSupabaseConfigured } = require("./config/supabase");

const app = express();

// =============================================================================
// MIDDLEWARE
// =============================================================================

app.use(cors());
app.use(express.json({ limit: "1mb" }));

// =============================================================================
// API ROUTES
// =============================================================================

app.use("/api/auth", require("./routes/authRoutes"));
app.use("/api/equipment", require("./routes/equipmentRoutes"));
app.use("/api/bookings", require("./routes/bookingRoutes"));
app.use("/api/payments", require("./routes/paymentRoutes"));
app.use("/api/reviews", require("./routes/reviewRoutes"));
app.use("/api/notifications", require("./routes/notificationRoutes"));
app.use("/api/admin", require("./routes/adminRoutes"));

// =============================================================================
// HEALTH & DATABASE CHECK ROUTES
// =============================================================================

app.get("/", (req, res) => {
    res.json({
        message: "Agriculture Equipment Sharing API (Supabase) is running"
    });
});

app.get("/test-db", async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { error } = await supabaseAdmin
            .from("profiles")
            .select("id")
            .limit(1);

        if (error) {
            throw error;
        }

        return res.json({
            message: "Supabase database connected successfully"
        });
    } catch (error) {
        return next(error);
    }
});

// =============================================================================
// 404 & CENTRALIZED ERROR HANDLER
// =============================================================================

app.use((req, res) => {
    res.status(404).json({
        message: "Route not found"
    });
});

app.use((err, req, res, next) => {
    if (err instanceof multer.MulterError) {
        const message =
            err.code === "LIMIT_FILE_SIZE"
                ? "Image file must be 5 MB or smaller"
                : err.message;
        return res.status(400).json({ message });
    }

    if (err?.type === "entity.parse.failed") {
        return res.status(400).json({ message: "Invalid JSON payload" });
    }

    const statusCode = err.statusCode || err.status || 500;
    if (statusCode >= 500) {
        console.error("Server Error:", err);
    }

    return res.status(statusCode).json({
        message:
            statusCode >= 500 && !err.statusCode
                ? "Internal server error"
                : err.message || "Request failed"
    });
});

// =============================================================================
// START SERVER
// =============================================================================

const PORT = process.env.PORT || 5000;

if (require.main === module) {
    app.listen(PORT, () => {
        console.log(`Server running on port ${PORT}`);
    });
}

module.exports = app;
