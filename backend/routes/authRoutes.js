const express = require("express");
const {
    registerUser,
    loginUser,
    getCurrentUser,
    updateCurrentUser
} = require("../controllers/authController");
const { authenticate } = require("../middleware/authenticate");
const { createRateLimiter } = require("../middleware/rateLimit");

const router = express.Router();

const authLimiter = createRateLimiter({
    windowMs: 15 * 60 * 1000,
    maxRequests: 25,
    message: "Too many authentication attempts. Please try again later."
});

router.post("/register", authLimiter, registerUser);
router.post("/login", authLimiter, loginUser);
router.get("/me", authenticate, getCurrentUser);
router.put("/me", authenticate, updateCurrentUser);

module.exports = router;
